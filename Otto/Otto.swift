import AppIntents
import BackgroundTasks
import SwiftUI

/// O Otto inteiro: o que ele sabe, o que está fazendo e quem ele chama.
@MainActor @Observable final class Otto {
    static let shared = Otto()
    enum Mood { case rest, hearing, thinking }

    private(set) var things = Things()
    private(set) var mood = Mood.rest
    private(set) var heard = ""
    private(set) var reply: Reply?
    private(set) var level = 0.0
    private(set) var computer: String? // o nome do computador ligado
    var scam: String? // o que conferir no É golpe?; vazio: ele pergunta o quê
    var camera = false // a câmera aberta para uma nota
    enum Pick: String { case photo, file }
    var pick: Pick? // escolhendo o que vai para o computador
    let mail: Carteiro
    var invite: Elo.Link? // o código que a câmera leu, esperando o sim da pessoa
    private(set) var slow = false // está pensando há mais tempo do que o normal
    let looks: Looks
    var pet: (String) -> Void = { _ in } // um gesto do bicho, em bicho/vivo.js

    var aloud = UserDefaults.standard.object(forKey: "falar") as? Bool ?? true { didSet { UserDefaults.standard.set(aloud, forKey: "falar") } }
    var stay = UserDefaults.standard.object(forKey: "ficar") as? Bool ?? true { didSet { UserDefaults.standard.set(stay, forKey: "ficar"); refresh() } }

    // Avisos que chegam sem ninguém pedir: só para quem liga.
    var rainy = UserDefaults.standard.bool(forKey: "chuva") { didSet { UserDefaults.standard.set(rainy, forKey: "chuva"); foresee(ask: rainy) } }
    var morning = UserDefaults.standard.bool(forKey: "bomDia") { didSet { UserDefaults.standard.set(morning, forKey: "bomDia"); foresee(ask: morning) } }
    var morningAt = UserDefaults.standard.object(forKey: "bomDiaHora") as? Int ?? 420 { didSet { UserDefaults.standard.set(morningAt, forKey: "bomDiaHora"); foresee() } }

    var weekly = UserDefaults.standard.bool(forKey: "semana") { didSet { UserDefaults.standard.set(weekly, forKey: "semana"); let on = weekly; Task { await warnings.weekly(on) } } }

    var alarm = Alarme.loud { didSet { Alarme.loud = alarm; refresh() } }

    @ObservationIgnored private let brain = Cerebro()
    @ObservationIgnored private let ear = Escuta()
    @ObservationIgnored private let mouth = Fala()
    @ObservationIgnored private let warnings = Avisos()
    @ObservationIgnored private var sayScam = false
    @ObservationIgnored private var working: Task<Void, Never>?
    @ObservationIgnored private var syncing: Task<Void, Never>?
    @ObservationIgnored private var looking: Task<Void, Never>?

    private init() {
        mail = Carteiro(brain.elo)
        brain.start()
        computer = brain.elo.link?.name
        looks = brain.looks() ?? Looks(creatures: [], colors: [])
        brain.changed = { [weak self] data in self?.changed(data) }
        brain.rang = { [weak self] data in self?.rang(data) }
        brain.open = { app, site in
            guard let url = URL(string: app) else { return }
            UIApplication.shared.open(url) { ok in if !ok, let url = URL(string: site) { UIApplication.shared.open(url) } }
        }
        #if targetEnvironment(simulator)
        if UserDefaults.standard.string(forKey: "ia") != nil { brain.keys(["gemini": "de-mentira", "groq": "de-mentira"]) } else { brain.keys(Chaves.all()) }
        #else
        brain.keys(Chaves.all())
        #endif
        ear.heard = { [weak self] in self?.heard = $0 }
        ear.level = { [weak self] in self?.level = $0 }
        warnings.act = { [weak self] in await self?.act($0, $1, $2) }
        warnings.begin()
        warnings.week = { [weak self] in self?.ask("resumo da semana") }
        mail.tell = { [weak self] in self?.arrived($0) }
        Casa.act = { [weak self] in await self?.act($0, $1, $2) }
        Casa.choose = { [weak self] id in _ = await self?.choose(id, onIsland: true) }
        Casa.listen = { [weak self] in self?.listen() }
        Task { await brain.act("nada", [:]) } // traz o que já está guardado
    }

    // ---------- conversa ----------
    func listen() {
        if mood == .hearing { return ear.finish() }
        stop()
        (mood, heard, reply) = (.hearing, "", nil)
        working = Task {
            do {
                let said = try await ear.listen()
                if Task.isCancelled { return }
                (mood, level) = (.rest, 0)
                if !said.isEmpty { await answer(said, spoken: true) }
            } catch {
                (mood, level) = (.rest, 0)
                print("microfone:", error)
                if case Escuta.Trouble.denied = error {
                    reply = Reply(ok: false, say: "Para eu ouvir, ligue o Microfone e o Reconhecimento de Fala nos Ajustes do iPhone, em Otto. Escrevendo eu também entendo.")
                } else {
                    var say = "O microfone não abriu. Tente de novo, ou escreva."
                    #if targetEnvironment(simulator)
                    say += " \(error)"
                    #endif
                    reply = Reply(ok: false, say: say)
                }
            }
        }
    }

    func ask(_ text: String) {
        stop()
        working = Task { await answer(text, spoken: false) }
    }

    /// Larga tudo: a fala, a escuta e a resposta que vinha.
    func stop() {
        working?.cancel()
        mouth.stop()
        if mood == .thinking { brain.stop() }
        mood = .rest
    }

    private func answer(_ text: String, spoken: Bool) async {
        (heard, reply, mood, slow) = (text, nil, .thinking, false)
        // Aconteça o que acontecer com a resposta, ele não fica pensando para sempre.
        let watch = Task {
            try await Task.sleep(for: .seconds(6))
            slow = true
            try await Task.sleep(for: .seconds(49))
            working?.cancel()
            brain.stop()
            finish(Reply(ok: false, say: "Isso demorou demais, então parei. Tente de novo."), spoken: spoken)
        }
        let got = await withTaskCancellationHandler { await brain.ask(text, spoken: spoken) } onCancel: { watch.cancel() }
        watch.cancel()
        if Task.isCancelled { return }
        finish(got, spoken: spoken)
    }

    @discardableResult func choose(_ id: String, onIsland: Bool = false) async -> Reply {
        let got = await brain.choose(id)
        finish(got, spoken: false)
        if onIsland { await warnings.show(got, things) { [weak self] in await self?.settle() } }
        return got
    }

    private func finish(_ got: Reply, spoken: Bool) {
        (reply, mood) = (got, .rest)
        pet(got.ok ? "feliz" : "triste")
        if got.camera == true { camera = true }
        if let one = got.pick.flatMap(Pick.init) { pick = one }
        if let check = got.check { (scam, sayScam) = (check, spoken) }
        if spoken, aloud, got.check == nil { mouth.say(got.say) }
        if !things.timers.isEmpty { Task { await warnings.mayWarn(things.timers); refresh() } }
    }

    /// Uma nota fotografada: o iPhone lê a letra, e as regras acham o total. A foto não é guardada.
    func receipt(_ photos: [Data]) {
        guard !photos.isEmpty else { return }
        stop()
        working = Task {
            (heard, reply, mood, slow) = ("Lendo a nota", nil, .thinking, false)
            var text = ""
            for photo in photos { text += await Recibo.read(photo) + "\n" }
            if Task.isCancelled { return }
            let got = await brain.receipt(text)
            if Task.isCancelled { return }
            heard = ""
            finish(got, spoken: false)
        }
    }

    // ---------- arquivos para o computador ----------
    func deliver(_ files: [URL]) { deliver { files } }
    func deliver(_ find: @escaping () async -> [URL]) {
        stop()
        (heard, reply) = ("", Reply(ok: true, say: "Mandando para o computador."))
        Task { // fora de working: um pedido novo não interrompe o envio
            let files = await find()
            let got = await mail.send(files)
            // As cópias das Fotos e as que outros apps deixaram já serviram.
            for url in files where url.path.hasPrefix(URL.temporaryDirectory.path) || url.path.contains("/Documents/Inbox/") { try? FileManager.default.removeItem(at: url) }
            arrived(got)
        }
    }

    /// Não atropela quem está falando com ele.
    private func arrived(_ got: Reply) {
        pet(got.ok ? "feliz" : "triste")
        guard mood == .rest else { return }
        (heard, reply) = ("", got)
    }

    /// O veredito do É golpe?: em voz alta, se foi assim que a pessoa perguntou.
    func tell(_ sentence: Sentence) {
        let say = [sentence.title, sentence.line, sentence.question?.ask].compactMap { $0 }.joined(separator: " ")
        reply = Reply(ok: true, say: say)
        pet(sentence.bad ? "surpreso" : "feliz")
        if sayScam, aloud { mouth.say(say) }
        sayScam = false
    }

    /// Pela Siri, sem abrir o app. A resposta fica na ilha.
    func quietly(_ text: String) async -> Reply {
        let got = await brain.ask(text, spoken: true)
        reply = got
        await settle()
        if things.timers.isEmpty { await warnings.show(got, things) { [weak self] in await self?.settle() } }
        return got
    }

    // ---------- toques ----------
    func act(_ name: String, _ id: String, _ label: String = "") async {
        if name == "done" || name == "again" { Alarme.hush(id) }
        if name == "done" { await warnings.close(id) }
        await brain.act(name == "done" ? "cancel" : name, ["id": id, "label": label, "kind": id, "color": id])
        // Tocou em Pausar quando já tinha acabado: é o mesmo que Feito.
        if name == "pause", !things.timers.contains(where: { $0.id == id }) { await warnings.close(id) }
        await settle()
    }

    // ---------- o Otto do computador ----------
    func open(_ url: URL) {
        if url.isFileURL { return deliver([url]) }
        if url.host() == "falar" { return listen() }
        guard url.host() == "ligar" else { return }
        invite = Elo.Link(url)
        if invite == nil { reply = Reply(ok: false, say: "Não entendi esse código. Abra outro nos ajustes do Otto do computador.") }
    }

    func join(_ link: Elo.Link) {
        stop()
        (heard, reply, mood, slow) = ("", nil, .thinking, false)
        working = Task {
            do {
                try await brain.elo.join(link)
                (computer, reply) = (link.name, Reply(ok: true, say: "Pronto, estou ligado ao \(link.name). Peça, por exemplo: abre o YouTube no computador."))
                brain.linked()
            } catch {
                reply = Reply(ok: false, say: (error as? Elo.Trouble) == .denied ? "O iPhone não me deixa ver a rede. Nos Ajustes dele, em Otto, ligue Rede Local e leia o código de novo." : "Não cheguei ao computador. Veja se os dois estão no mesmo Wi-Fi, se o Windows permitiu o Otto na rede, e leia o código de novo.")
            }
            pet(reply?.ok == true ? "feliz" : "triste")
            mood = .rest
        }
    }

    /// Voltou para a frente: o que ele anotou longe de casa vai agora.
    func nudge() { if computer != nil { brain.linked() } }

    func leave() {
        brain.elo.forget()
        computer = nil
        brain.linked()
    }

    func test(_ company: String) async -> Verdict { await brain.test(company) }

    func save(_ key: String, for company: String) -> Bool {
        let ok = Chaves.save(company, key)
        brain.keys(Chaves.all())
        return ok
    }

    // ---------- por dentro ----------
    private func changed(_ data: Data) {
        let city = things.city
        do { things = try JSONDecoder().decode(Things.self, from: data) } catch { return print("estado:", error) }
        if things.city != city { foresee() }
        refresh()
    }

    private func rang(_ data: Data) {
        guard let timer = try? JSONDecoder().decode(Things.Clock.self, from: data), let end = timer.end, end.timeIntervalSinceNow > -60 else { return }
        let name = Avisos.name(timer.label)
        reply = Reply(ok: true, say: name.isEmpty ? "Acabou o tempo." : "Deu a hora: \(name).")
        heard = ""
        pet("surpreso")
    }

    func refresh() {
        guard syncing == nil else { return }
        syncing = Task {
            try? await Task.sleep(for: .milliseconds(60)) // várias mudanças juntas viram uma só
            syncing = nil
            await settle()
        }
    }

    // ---------- chuva e bom dia ----------
    static let round = "br.otto.iphone.ceu"

    /// Várias mudanças juntas viram uma consulta só.
    func foresee(ask: Bool = false) {
        looking?.cancel()
        looking = Task {
            try? await Task.sleep(for: .milliseconds(400))
            if Task.isCancelled { return }
            if ask { await warnings.mayTell() }
            await lookUp()
        }
    }

    /// Refaz os avisos com a previsão de agora. O iPhone chama de tempos em tempos, quando acha melhor.
    func lookUp() async {
        let on = rainy || morning
        if on {
            let next = BGAppRefreshTaskRequest(identifier: Self.round)
            next.earliestBeginDate = .now.addingTimeInterval(2 * 3600)
            try? BGTaskScheduler.shared.submit(next)
        }
        await warnings.foresee(on ? await brain.sky(morningAt) : nil, rainy: rainy, morning: morning)
        await settle()
    }

    private func settle() async { await warnings.sync(things, stay: stay) }
}

@main struct OttoApp: App {
    @State private var otto = Otto.shared
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            Tela(otto: otto)
                .preferredColorScheme(.dark)
                .onOpenURL { otto.open($0) }
                .onChange(of: phase) { otto.mail.watch(phase == .active); if phase == .active { otto.refresh(); otto.nudge(); if otto.rainy || otto.morning { otto.foresee() } } }
                .task {
                    #if targetEnvironment(simulator)
                    // Para fotografar no simulador: -pede "timer de 10 minutos"
                    if let text = UserDefaults.standard.string(forKey: "liga"), let url = URL(string: text) {
                        otto.open(url)
                        if UserDefaults.standard.bool(forKey: "aceita"), let link = otto.invite { otto.invite = nil; otto.join(link); try? await Task.sleep(for: .seconds(4)) }
                    }
                    // A folha de compartilhar com uma mensagem, para a prova tocar em "É golpe?".
                    if let text = UserDefaults.standard.string(forKey: "compartilha"), let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
                        try? await Task.sleep(for: .seconds(1))
                        scene.keyWindow?.rootViewController?.present(UIActivityViewController(activityItems: [text], applicationActivities: nil), animated: true)
                    }
                    if let path = UserDefaults.standard.string(forKey: "manda") { otto.deliver([URL(filePath: path)]) }
                    if let path = UserDefaults.standard.string(forKey: "nota"), let photo = try? Data(contentsOf: URL(filePath: path)) { otto.receipt([photo]) }
                    if let text = UserDefaults.standard.string(forKey: "pede") { for one in text.split(separator: "|") { otto.ask(String(one)); try? await Task.sleep(for: .seconds(1.5)) } }
                    #endif
                }
        }
        .backgroundTask(.appRefresh(Otto.round)) { await Otto.shared.lookUp() }
    }
}

// ---------- Siri e Atalhos ----------
struct PedirIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Pedir ao Otto"
    static let description = IntentDescription("Timer, lembrete, gasto, nota, tempo ou uma pergunta, sem abrir o app.")
    @Parameter(title: "Pedido", requestValueDialog: "O que você quer?") var text: String

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let got = await Otto.shared.quietly(text)
        return .result(dialog: "\(got.say)")
    }
}

struct Atalhos: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: FalarIntent(), phrases: ["Falar com o \(.applicationName)", "Abrir o \(.applicationName) ouvindo"], shortTitle: "Falar com o Otto", systemImageName: "waveform")
        AppShortcut(intent: PedirIntent(), phrases: ["Pedir ao \(.applicationName)", "Pergunta pro \(.applicationName)"], shortTitle: "Pedir ao Otto", systemImageName: "text.bubble")
    }
}
