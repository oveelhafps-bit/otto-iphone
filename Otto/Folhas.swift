import PhotosUI
import QuickLook
import SwiftUI

private func reais(_ cents: Int) -> String { (Double(cents) / 100).formatted(.currency(code: "BRL").locale(Locale(identifier: "pt_BR"))) }

/// O que ele guarda para a pessoa, para ver e apagar.
struct Coisas: View {
    let otto: Otto
    @State private var shown: URL?
    var body: some View {
        let things = otto.things
        List {
            Section {
                if things.money.last.isEmpty { empty("Diga “gastei 15 reais no lanche” e ele aparece aqui.") }
                ForEach(things.money.last) { entry in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.what.isEmpty ? (entry.kind == "income" ? "Entrada" : "Gasto") : Avisos.name(entry.what))
                            Text(entry.day.split(separator: "-").dropFirst().reversed().joined(separator: "/")).font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text((entry.kind == "income" ? "+" : "") + reais(entry.cents)).monospacedDigit()
                    }
                }
                .onDelete { remove("money-remove", $0.map { things.money.last[$0].id }) }
                Button { otto.camera = true } label: { Label("Fotografar uma nota", systemImage: "camera.fill") }.foregroundStyle(.primary)
            } header: { Text(things.money.month.spent > 0 ? "Gastos, \(reais(things.money.month.spent)) no mês" : "Gastos") }
            Section("Quem deve") {
                if things.owed.isEmpty { empty("Diga “o João me deve 50 reais” ou “devo 30 pra Ana”.") }
                ForEach(things.owed) { debt in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(debt.cents > 0 ? "\(debt.name) te deve" : "Você deve para \(debt.name)")
                            if !debt.what.isEmpty { Text(Avisos.name(debt.what)).font(.footnote).foregroundStyle(.secondary) }
                        }
                        Spacer()
                        Text(reais(abs(debt.cents))).monospacedDigit()
                    }
                }
                .onDelete { remove("owed-remove", $0.map { things.owed[$0].id }) }
            }
            if otto.computer != nil || !otto.mail.papers.isEmpty {
                Section("Do computador") {
                    if otto.mail.papers.isEmpty { empty("No PC, diga “manda esse arquivo pro iPhone” e ele aparece aqui.") }
                    ForEach(otto.mail.papers) { paper in
                        HStack {
                            Button { shown = paper.url } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(paper.id).lineLimit(1).truncationMode(.middle)
                                    Text(Int64(paper.size).formatted(.byteCount(style: .file))).font(.footnote).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                            }
                            .foregroundStyle(.primary)
                            ShareLink(item: paper.url) { Image(systemName: "square.and.arrow.up").frame(width: 44, height: 44) }.accessibilityLabel("Compartilhar \(paper.id)")
                        }
                        .buttonStyle(.borderless)
                    }
                    .onDelete { for paper in $0.map({ otto.mail.papers[$0] }) { otto.mail.remove(paper) } }
                    Button { otto.pick = .photo } label: { Label("Mandar fotos para o computador", systemImage: "photo") }.foregroundStyle(.primary)
                    Button { otto.pick = .file } label: { Label("Mandar um arquivo", systemImage: "doc") }.foregroundStyle(.primary)
                }
            }
            notes("Compras", "compras", "Diga “põe leite na lista de compras”.")
            notes("Tarefas", "tarefas", "Diga “põe lavar o carro na lista de tarefas”.")
            notes("Notas", nil, "Diga “anota que a vaga é a 42”.")
            Section("O que eu lembro de você") {
                if things.memory.isEmpty { empty("Diga “lembra que eu não como carne”.") }
                ForEach(things.memory) { Text($0.text) }.onDelete { remove("memory-remove", $0.map { things.memory[$0].id }) }
            }
        }
        .fontDesign(.rounded)
        .contentMargins(.top, 34, for: .scrollContent)
        .quickLookPreview($shown)
        .onAppear { otto.mail.list() }
    }

    private func notes(_ name: String, _ list: String?, _ tip: String) -> some View {
        let items = otto.things.notes.filter { $0.list == list }
        return Section(name) {
            if items.isEmpty { empty(tip) }
            ForEach(items) { Text($0.text) }.onDelete { remove("note-remove", $0.map { items[$0].id }) }
        }
    }

    private func empty(_ text: String) -> some View { Text(text).foregroundStyle(.secondary) }
    private func remove(_ action: String, _ ids: [String]) { Task { for id in ids { await otto.act(action, id) } } }
}

/// "Isso é golpe?" pedido aqui no app: o que veio na frase, o que está copiado, ou um print escolhido.
struct Conferir: View {
    let otto: Otto
    @State private var golpe = Golpe()
    @State private var print: PhotosPickerItem?
    @State private var source = Golpe.Source.nothing
    @Environment(\.openURL) private var open

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if source == .nothing {
                VStack(alignment: .leading, spacing: 14) {
                    Text("O que eu confiro?").font(.system(size: 26, weight: .bold, design: .rounded))
                    Text("Copie a mensagem ou o link, ou escolha um print. Em qualquer app, Compartilhar com o Otto também funciona.").foregroundStyle(.secondary)
                    PasteButton(payloadType: String.self) { texts in if let text = texts.first { Task { @MainActor in source = .text(text) } } }.tint(.white).foregroundStyle(.black).buttonBorderShape(.capsule)
                }
                .padding(24)
            } else {
                GolpeView(golpe: golpe, help: { open(URL(string: GolpePage.site.absoluteString + "#cai")!) }, again: check)
            }
            PhotosPicker(selection: $print, matching: .images) { Chip(text: source == .nothing ? "Escolher um print" : "Conferir um print") }.buttonStyle(.plain).padding(24)
            Spacer(minLength: 0)
        }
        .fontDesign(.rounded)
        .padding(.top, 20)
        .task { if let text = otto.scam, !text.isEmpty { source = .text(text) } }
        .onChange(of: source) { check() }
        .onChange(of: print) { Task { if let data = try? await print?.loadTransferable(type: Data.self) { source = .image(data) } } }
    }

    private func check() { golpe.check(source) { otto.tell($0) } }
}

struct Ajustes: View {
    @Bindable var otto: Otto
    var body: some View {
        List {
            Section("Quem ele é") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                    form("", "Pílula")
                    ForEach(otto.looks.creatures) { form($0.id, $0.name) }
                }
                .padding(.vertical, 6)
                HStack {
                    ForEach(otto.looks.colors) { tint in
                        Button { Task { await otto.act("color", tint.id) } } label: {
                            Circle().fill(Color(hex: tint.body)).stroke(.white.opacity(tint.id == otto.things.color ? 1 : 0.22), lineWidth: tint.id == otto.things.color ? 3 : 1).frame(width: 30, height: 30).frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .accessibilityLabel(tint.name)
                    }
                }
                .buttonStyle(.plain)
            }
            Section {
                Toggle("Ficar na ilha", isOn: $otto.stay)
                Toggle("Responder em voz alta", isOn: $otto.aloud)
                Toggle("Timer toca no silencioso", isOn: $otto.alarm)
            } footer: { Text("O iPhone tira o Otto da ilha depois de 8 horas. Ele volta quando você abre o app.") }
            Section {
                Toggle("Vai chover", isOn: $otto.rainy)
                Toggle("Bom dia", isOn: $otto.morning)
                if otto.morning { DatePicker("Hora do bom dia", selection: morningAt, displayedComponents: .hourAndMinute) }
                Toggle("Resumo da semana", isOn: $otto.weekly)
            } header: { Text("Avisar sozinho") } footer: {
                Text(otto.things.city.map { "Uma hora antes da chuva em \($0), e um resumo do dia de manhã. Abra o Otto de vez em quando: é quando a previsão com certeza se atualiza." } ?? "Primeiro me conte a sua cidade. Diga ou escreva “moro em Recife”.")
            }
            Section {
                ForEach(Chaves.companies) { KeyRow(company: $0, otto: otto) }
            } header: { Text("Chaves grátis para conversar") } footer: {
                Text("Uma já basta. Elas ficam no cofre deste iPhone, e cada uma só vai para a empresa dela. Timer, gasto, nota e tempo funcionam sem chave.")
            }
            Section {
                if let name = otto.computer {
                    HStack {
                        Text("Ligado ao \(name)")
                        Spacer()
                        Button("Desligar", role: .destructive) { otto.leave() }.buttonStyle(.borderless)
                    }
                } else {
                    Text("No Otto do PC, abra os ajustes e toque em Ligar em “Otto do iPhone”. Depois aponte a câmera do iPhone para o código.")
                }
            } header: { Text("Otto do computador") } footer: {
                Text(otto.computer == nil ? "Aí você pede aqui e acontece lá. Os dois precisam estar no mesmo Wi-Fi." : "Diga “abre o Spotify no computador”, “como tá meu PC?” ou “manda uma foto pro computador”. Os gastos daqui também vão para as contas de lá.")
            }
            Section("Chamar sem abrir o app") {
                Text("Botão de Ação: Ajustes do iPhone, Botão de Ação, Atalho, Falar com o Otto.")
                Text("Siri: diga “Pedir ao Otto”.")
                Text("Mensagem estranha: em qualquer app, toque em Compartilhar e no Otto.")
            }
            Section {} footer: { Text(Self.version) }
        }
        .fontDesign(.rounded)
        .contentMargins(.top, 34, for: .scrollContent)
    }

    /// O número da montagem é a data dela: 202612310045.
    private static let version: String = {
        let made = Array(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "")
        guard made.count == 12 else { return "Versão de teste" }
        let part = { (from: Int) in String(made[from ..< from + 2]) }
        return "Versão de \(part(6))/\(part(4)), às \(part(8)):\(part(10))"
    }()

    private var morningAt: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: otto.morningAt / 60, minute: otto.morningAt % 60, second: 0, of: .now) ?? .now
        } set: {
            let time = Calendar.current.dateComponents([.hour, .minute], from: $0)
            otto.morningAt = (time.hour ?? 7) * 60 + (time.minute ?? 0)
        }
    }

    private func form(_ id: String, _ name: String) -> some View {
        let on = (otto.things.creature ?? "") == id
        return Button { Task { await otto.act("creature", id) } } label: {
            VStack(spacing: 6) {
                Image("\(id.isEmpty ? "pill" : id)-\(otto.things.color)-grande").resizable().scaledToFit().frame(height: 34)
                Text(name).font(.system(size: 12, weight: .medium, design: .rounded)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 76)
            .background(.white.opacity(on ? 0.18 : 0.05), in: .rect(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

private struct KeyRow: View {
    let company: Chaves.Company
    let otto: Otto
    @State private var key = ""
    @State private var saved = false
    @State private var failed = false
    @State private var testing = false
    @State private var verdict: Verdict?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(company.name)
                Spacer()
                if saved { Button("Tirar") { _ = otto.save("", for: company.id); (saved, verdict) = (false, nil) }.foregroundStyle(.red) } else { Link("Pegar uma", destination: company.page) }
            }
            if saved {
                HStack(alignment: .firstTextBaseline) {
                    Text(testing ? "Testando" : verdict?.message ?? "Guardada").font(.footnote).foregroundStyle(verdict?.ok == false && !testing ? .red : .secondary)
                    Spacer()
                    Button("Testar", action: test).disabled(testing)
                }
            } else {
                SecureField("Cole a chave aqui", text: $key).textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.done).onSubmit(save).onChange(of: key) { if key.count > 30 { save() } }
                if failed { Text("O iPhone não guardou a chave. Tente de novo.").font(.footnote).foregroundStyle(.red) }
            }
        }
        .buttonStyle(.borderless)
        .onAppear { saved = Chaves.read(company.id) != nil }
    }

    private func save() {
        guard key.count > 10 else { return }
        failed = !otto.save(key, for: company.id)
        saved = !failed
        if saved { key = ""; test() }
    }

    private func test() {
        testing = true
        Task {
            verdict = await otto.test(company.id)
            testing = false
        }
    }
}
