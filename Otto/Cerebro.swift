import Foundation
import JavaScriptCore

/// As regras do Otto, em JavaScript, as mesmas do PC (veja cerebro/index.js), e o que o iPhone empresta a elas.
@MainActor final class Cerebro {
    var changed: (Data) -> Void = { _ in }
    var rang: (Data) -> Void = { _ in }
    var open: (_ app: String, _ site: String) -> Void = { _, _ in }

    private let js = JSContext()!
    private let casa: JSValue
    private var clocks: [Int: Timer] = [:]
    private var asked: [Int: Task<Void, Never>] = [:]
    private let net = URLSession(configuration: .ephemeral, delegate: NoDetour(), delegateQueue: nil)
    private let files: Files
    let elo = Elo()

    init(files: Files = Files()) {
        self.files = files
        casa = JSValue(newObjectIn: js)
        js.exceptionHandler = { _, error in print("cérebro:", error?.toString() ?? "") }
        js.setObject(casa, forKeyedSubscript: "casa" as NSString)

        casa.setObject({ [files] (name: String) -> Any in files.read(name) } as @convention(block) (String) -> Any, forKeyedSubscript: "le" as NSString)
        casa.setObject({ [files] (name: String, text: String) -> Bool in files.write(name, text) } as @convention(block) (String, String) -> Bool, forKeyedSubscript: "guarda" as NSString)
        casa.setObject({ [weak self] (id: Int, ms: Double) in MainActor.assumeIsolated { self?.wait(id, ms) } } as @convention(block) (Int, Double) -> Void, forKeyedSubscript: "espera" as NSString)
        casa.setObject({ [weak self] (id: Int) in MainActor.assumeIsolated { self?.clocks.removeValue(forKey: id)?.invalidate() } } as @convention(block) (Int) -> Void, forKeyedSubscript: "larga" as NSString)
        casa.setObject({ [weak self] (id: Int, json: String) in MainActor.assumeIsolated { self?.fetch(id, json) } } as @convention(block) (Int, String) -> Void, forKeyedSubscript: "pede" as NSString)
        casa.setObject({ [weak self] (id: Int) in MainActor.assumeIsolated { self?.asked.removeValue(forKey: id)?.cancel() } } as @convention(block) (Int) -> Void, forKeyedSubscript: "desiste" as NSString)
        casa.setObject({ [weak self] (id: Int, json: String) in MainActor.assumeIsolated { self?.computer(id, json) } } as @convention(block) (Int, String) -> Void, forKeyedSubscript: "pc" as NSString)
        casa.setObject({ [weak self] (id: Int) in MainActor.assumeIsolated { self?.wake(id) } } as @convention(block) (Int) -> Void, forKeyedSubscript: "acorda" as NSString)
        casa.setObject({ [weak self] (app: String, site: String) in MainActor.assumeIsolated { self?.open(app, site) } } as @convention(block) (String, String) -> Void, forKeyedSubscript: "abre" as NSString)
        casa.setObject({ [weak self] (json: String) in MainActor.assumeIsolated { self?.changed(Data(json.utf8)) } } as @convention(block) (String) -> Void, forKeyedSubscript: "mudou" as NSString)
        casa.setObject({ [weak self] (json: String) in MainActor.assumeIsolated { self?.rang(Data(json.utf8)) } } as @convention(block) (String) -> Void, forKeyedSubscript: "tocou" as NSString)
    }

    func start() {
        guard let url = Bundle.main.url(forResource: "cerebro", withExtension: "js"), let code = try? String(contentsOf: url, encoding: .utf8) else { return }
        js.evaluateScript(code, withSourceURL: url)
        otto?.invokeMethod("start", withArguments: [])
        linked()
    }

    /// Conta às regras se há um computador ligado, e qual ligação é.
    func linked() { otto?.invokeMethod("computer", withArguments: [elo.mark]) }

    private struct Heard: Encodable { var error: String?; var text: String? }

    private func computer(_ id: Int, _ json: String) {
        Task {
            var heard = Heard()
            do { heard.text = try await elo.say(json) } catch { heard.error = (error as? Elo.Trouble)?.rawValue ?? "away" }
            back(id, heard)
        }
    }

    private func wake(_ id: Int) {
        Task {
            var heard = Heard()
            do { try await elo.wake() } catch { heard.error = (error as? Elo.Trouble)?.rawValue ?? "away" }
            back(id, heard)
        }
    }

    private func back(_ id: Int, _ heard: Heard) {
        guard let data = try? JSONEncoder().encode(heard) else { return }
        casa.invokeMethod("volta", withArguments: [id, String(decoding: data, as: UTF8.self)])
    }

    func keys(_ keys: [String: String]) {
        guard let data = try? JSONEncoder().encode(keys) else { return }
        otto?.invokeMethod("keys", withArguments: [String(decoding: data, as: UTF8.self)])
    }

    func ask(_ text: String, spoken: Bool) async -> Reply { await reply { self.otto?.invokeMethod("ask", withArguments: [text, spoken, $0]) } }
    func choose(_ id: String) async -> Reply { await reply { self.otto?.invokeMethod("choose", withArguments: [id, $0]) } }
    func test(_ company: String) async -> Verdict {
        let json = await call { self.otto?.invokeMethod("test", withArguments: [company, $0]) }
        return (try? JSONDecoder().decode(Verdict.self, from: Data(json.utf8))) ?? Verdict(ok: false, message: "O teste não terminou.")
    }

    func receipt(_ text: String) async -> Reply { await reply { self.otto?.invokeMethod("receipt", withArguments: [text, $0]) } }

    func sky(_ minutes: Int) async -> Sky? {
        let json = await call { self.otto?.invokeMethod("sky", withArguments: [minutes, $0]) }
        return try? JSONDecoder().decode(Sky.self, from: Data(json.utf8))
    }

    func act(_ name: String, _ value: [String: String]) async {
        let json = String(decoding: (try? JSONEncoder().encode(value)) ?? Data("{}".utf8), as: UTF8.self)
        _ = await call { self.otto?.invokeMethod("act", withArguments: [name, json, $0]) }
    }

    func stop() { otto?.invokeMethod("stop", withArguments: []) }
    func looks() -> Looks? { otto?.invokeMethod("looks", withArguments: []).toString().flatMap { try? JSONDecoder().decode(Looks.self, from: Data($0.utf8)) } }

    private var otto: JSValue? { js.objectForKeyedSubscript("Otto") }

    private func reply(_ run: @escaping (JSValue) -> Void) async -> Reply {
        let json = await call(run)
        return (try? JSONDecoder().decode(Reply.self, from: Data(json.utf8))) ?? Reply(ok: false, say: "Algo deu errado aqui dentro. Tente de novo.")
    }

    private func call(_ run: @escaping (JSValue) -> Void) async -> String {
        guard otto?.isObject == true else { return "" }
        return await withCheckedContinuation { next in
            let done: @convention(block) (String) -> Void = { next.resume(returning: $0) }
            run(JSValue(object: done, in: js))
        }
    }

    private func wait(_ id: Int, _ ms: Double) {
        clocks[id] = .scheduledTimer(withTimeInterval: ms / 1000, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.clocks.removeValue(forKey: id) != nil else { return }
                self.casa.invokeMethod("toca", withArguments: [id])
            }
        }
    }

    private struct Request: Decodable {
        var url: String
        var method: String
        var headers: [String: String]
        var body: String?
    }

    private struct Answer: Encodable {
        var error: String?
        var status = 0
        var headers: [String: String] = [:]
        var text = ""
    }

    private func fetch(_ id: Int, _ json: String) {
        asked[id] = Task { [net] in
            let answer = await Self.answer(json, net)
            guard self.asked.removeValue(forKey: id) != nil, let data = try? JSONEncoder().encode(answer) else { return }
            self.casa.invokeMethod("chega", withArguments: [id, String(decoding: data, as: UTF8.self)])
        }
    }

    private nonisolated static func answer(_ json: String, _ net: URLSession) async -> Answer {
        guard let ask = try? JSONDecoder().decode(Request.self, from: Data(json.utf8)), let url = URL(string: ask.url), url.scheme == "https" else { return Answer(error: "ERR_INVALID_URL") }
        #if targetEnvironment(simulator)
        // A prova põe uma IA de mentira no lugar das de verdade: -ia http://localhost:8123
        let place = UserDefaults.standard.string(forKey: "ia").flatMap { URL(string: $0 + url.path) } ?? url
        #else
        let place = url
        #endif
        var request = URLRequest(url: place, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 60)
        request.httpMethod = ask.method
        request.httpBody = ask.body.map { Data($0.utf8) }
        for (name, value) in ask.headers { request.setValue(value, forHTTPHeaderField: name) }
        do {
            let (data, response) = try await net.data(for: request)
            guard let http = response as? HTTPURLResponse, data.count < 4_000_000 else { return Answer(error: "ERR_CONNECTION_FAILED") }
            var headers: [String: String] = [:]
            for (name, value) in http.allHeaderFields { headers["\(name)".lowercased()] = "\(value)" }
            return Answer(status: http.statusCode, headers: headers, text: String(decoding: data, as: UTF8.self))
        } catch {
            let code = (error as? URLError)?.code
            return Answer(error: code == .timedOut ? "ERR_TIMED_OUT" : code == .serverCertificateUntrusted ? "ERR_CERT_AUTHORITY_INVALID" : "ERR_INTERNET_DISCONNECTED")
        }
    }
}

/// Um desvio de endereço levaria a chave junto.
private final class NoDetour: NSObject, URLSessionTaskDelegate {
    func urlSession(_: URLSession, task _: URLSessionTask, willPerformHTTPRedirection _: HTTPURLResponse, newRequest _: URLRequest) async -> URLRequest? { nil }
}

/// Um arquivo para cada coisa, só neste iPhone.
struct Files {
    let folder = URL.applicationSupportDirectory.appending(path: "otto")

    /// "" se não existe; nulo se existe e não abriu, para ninguém escrever por cima.
    func read(_ name: String) -> Any {
        let file = folder.appending(path: "\(name).json")
        guard FileManager.default.fileExists(atPath: file.path) else { return "" }
        return (try? String(contentsOf: file, encoding: .utf8)) ?? NSNull()
    }

    func write(_ name: String, _ text: String) -> Bool {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data(text.utf8).write(to: folder.appending(path: "\(name).json"), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            return true
        } catch { return false }
    }
}

/// A chuva e o bom dia, em frases prontas (cerebro/ceu.js).
struct Sky: Decodable {
    struct Rain: Decodable {
        var until: Double
        var warn: Double?
        var title: String
        var text: String
        var say: String
        var end: Date { Date(timeIntervalSince1970: until / 1000) }
    }
    struct Morning: Decodable { var at: Double; var title: String; var text: String }
    var fresh: Bool
    var rain: Rain?
    var mornings: [Morning]
}

struct Verdict: Decodable { var ok: Bool; var message: String }

struct Reply: Decodable {
    var ok: Bool
    var say: String
    var title = ""
    var text = ""
    var code: String?
    var by: String?
    var buttons: [NaIlha.Choice] = []
    var spent = false
    var check: String? // conferir isto no É golpe?
    var camera: Bool? // abrir a câmera para uma nota
    var pick: String? // escolher uma foto ou um arquivo para o computador

    init(ok: Bool, say: String) { (self.ok, self.say) = (ok, say) }
}

struct Looks: Decodable {
    struct Creature: Decodable, Identifiable { var id: String; var name: String }
    struct Tint: Decodable, Identifiable { var id: String; var name: String; var body: String }
    var creatures: [Creature]
    var colors: [Tint]
}

struct Things: Decodable {
    struct Clock: Decodable, Identifiable {
        var id: String
        var label: String?
        var createdAt: Double?
        var endsAt: Double?
        var left: Double?
        var end: Date? { endsAt.map { Date(timeIntervalSince1970: $0 / 1000) } }
    }
    struct Note: Decodable, Identifiable { var id: String; var text: String; var list: String? }
    struct Fact: Decodable, Identifiable { var id: String; var text: String }

    struct Money: Decodable {
        struct Month: Decodable { var spent = 0; var income = 0 }
        struct Entry: Decodable, Identifiable { var id: String; var what: String; var cents: Int; var kind: String; var day: String }
        var month = Month()
        var last: [Entry] = []
    }

    /// Quem deve a ela (positivo) e a quem ela deve.
    struct Debt: Decodable, Identifiable { var id: String; var name: String; var cents: Int; var what: String }

    var timers: [Clock] = []
    var owed: [Debt] = []
    var notes: [Note] = []
    var memory: [Fact] = []
    var money = Money()
    var creature: String?
    var color = "pink"
    var body = "#ff9fc6"
    var city: String?
}
