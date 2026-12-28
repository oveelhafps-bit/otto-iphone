import CryptoKit
import Foundation
import Network

/// A ligação com o Otto do computador, só pela rede de casa. A chave veio do código na tela dele (src/main/phone.js), fica no
/// cofre deste iPhone, e tudo o que vai e volta é cifrado com ela. Uma linha vai, uma linha volta.
@MainActor final class Elo {
    enum Trouble: String, Error { case away, lost, denied, unknown }

    struct Link: Codable, Equatable {
        var name: String
        var port: UInt16
        var key: Data
        var places: [String]
        var macs: [String]? // a placa de rede dele, para acordá-lo
        enum CodingKeys: String, CodingKey { case name = "n", port = "p", key = "k", places = "h", macs = "m" }

        /// otto://ligar?d=... Só serve um endereço de dentro de casa.
        init?(_ url: URL) {
            guard var text = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "d" })?.value, text.count < 2000 else { return nil }
            text = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
            text += String(repeating: "=", count: (4 - text.count % 4) % 4)
            guard let data = Data(base64Encoded: text), var link = try? JSONDecoder().decode(Link.self, from: data), link.key.count == 32, link.port > 0 else { return nil }
            link.places = link.places.filter(Self.near)
            link.name = String(link.name.prefix(40))
            guard !link.places.isEmpty, !link.name.isEmpty else { return nil }
            self = link
        }

        static func near(_ place: String) -> Bool {
            if place.hasSuffix(".local") { return place.count < 80 }
            let n = place.split(separator: ".", omittingEmptySubsequences: false).compactMap { UInt8($0) }
            guard n.count == 4, place.allSatisfy({ $0.isNumber || $0 == "." }) else { return false }
            return n[0] == 10 || (n[0] == 192 && n[1] == 168) || (n[0] == 172 && (16 ... 31).contains(n[1])) || (n[0] == 169 && n[1] == 254)
        }
    }

    private(set) var link: Link?

    init() { link = Chaves.read("pc").flatMap { try? JSONDecoder().decode(Link.self, from: Data($0.utf8)) } }

    /// Diz qual ligação é, sem dizer a chave.
    var mark: String { link.map { SHA256.hash(data: $0.key).prefix(6).map { String(format: "%02x", $0) }.joined() } ?? "" }

    func join(_ new: Link) async throws {
        struct Hello: Encodable { var `do` = "hello"; var name = "iPhone" }
        let json = String(decoding: try JSONEncoder().encode(Hello()), as: UTF8.self)
        // Na primeira vez o iPhone pergunta se o Otto pode ver a rede, e a pessoa leva um tempo para responder.
        _ = try await send(json, new, patience: 25)
        keep(new)
    }

    private var last: Task<Void, Never>?

    /// Um pedido por vez: o computador só aceita número que cresce, e dois juntos poderiam chegar trocados.
    func say(_ json: String) async throws -> String {
        let before = last
        let mine = Task { () throws -> String in
            await before?.value
            return try await talk(json)
        }
        last = Task { _ = try? await mine.value }
        return try await mine.value
    }

    private func talk(_ json: String) async throws -> String {
        guard let link else { throw Trouble.away }
        let answer = try await send(json, link, patience: 2.5)
        // O computador pode mudar de endereço: ele conta os de agora em cada resposta.
        struct Now: Decodable { var places: [String]?; var macs: [String]?; var name: String? }
        if let now = try? JSONDecoder().decode(Now.self, from: Data(answer.utf8)), self.link?.key == link.key {
            var moved = link
            if let places = now.places?.filter(Link.near), !places.isEmpty { moved.places = places }
            if let macs = now.macs?.filter({ Acorda.packet($0) != nil }), !macs.isEmpty { moved.macs = Array(macs.prefix(4)) }
            if moved != link { keep(moved) }
        }
        return answer
    }

    /// O computador está dormindo: chama a placa de rede dele e espera o Otto de lá responder.
    func wake() async throws {
        guard let link else { throw Trouble.away }
        let calls = (link.macs ?? []).compactMap(Acorda.packet)
        guard !calls.isEmpty else { throw Trouble.unknown }
        let end = Date().addingTimeInterval(25)
        repeat {
            Acorda.send(calls, link.places)
            do { _ = try await say("{\"do\":\"hello\"}"); return } catch Trouble.denied { throw Trouble.denied } catch {}
            try? await Task.sleep(for: .seconds(1))
        } while Date() < end
        throw Trouble.away
    }

    func forget() {
        link = nil
        Chaves.save("pc", "")
    }

    private func keep(_ new: Link) {
        link = new
        if let data = try? JSONEncoder().encode(new) { Chaves.save("pc", String(decoding: data, as: UTF8.self)) }
    }

    /// Só cresce, mesmo que o relógio do iPhone ande para trás.
    private func number() -> Int {
        let next = max(UserDefaults.standard.integer(forKey: "elo") + 1, Int(Date().timeIntervalSince1970 * 1000))
        UserDefaults.standard.set(next, forKey: "elo")
        return next
    }

    private struct Line: Codable { var n: Int; var c: String }

    private func send(_ json: String, _ link: Link, patience: Double) async throws -> String {
        let (n, key) = (number(), SymmetricKey(data: link.key))
        guard let box = try AES.GCM.seal(Data(json.utf8), using: key, authenticating: Data("otto1>\(n)".utf8)).combined else { throw Trouble.away }
        let line = try JSONEncoder().encode(Line(n: n, c: box.base64EncodedString())) + Data([10])
        let call = try await Call.first(link.places, link.port, patience)
        defer { call.close() }
        let back = try await call.trade(line)
        guard let got = try? JSONDecoder().decode(Line.self, from: back), got.n == n, let sealed = Data(base64Encoded: got.c),
              let open = try? AES.GCM.open(AES.GCM.SealedBox(combined: sealed), using: key, authenticating: Data("otto1<\(n)".utf8)) else { throw Trouble.lost }
        return String(decoding: open, as: UTF8.self)
    }
}

/// O pacote que acorda uma placa de rede: seis FF e o endereço dela dezesseis vezes. Vai direto ao endereço do computador,
/// porque falar com a rede inteira de uma vez pede uma licença que a Apple não dá a uma conta grátis.
enum Acorda {
    nonisolated static func packet(_ mac: String) -> Data? {
        let parts = mac.split(separator: ":", omittingEmptySubsequences: false)
        let bytes = parts.compactMap { $0.count == 2 ? UInt8($0, radix: 16) : nil }
        guard parts.count == 6, bytes.count == 6, bytes.contains(where: { $0 != 0 }) else { return nil }
        return Data(repeating: 0xFF, count: 6) + (0 ..< 16).flatMap { _ in bytes }
    }

    static func send(_ packets: [Data], _ places: [String]) {
        for place in places where !place.hasSuffix(".local") {
            for port in [NWEndpoint.Port(rawValue: 9)!, NWEndpoint.Port(rawValue: 7)!] {
                let how = NWParameters.udp
                how.prohibitedInterfaceTypes = [.cellular]
                let line = NWConnection(host: NWEndpoint.Host(place), port: port, using: how)
                line.start(queue: .main)
                for packet in packets { line.send(content: packet, completion: .contentProcessed { _ in }) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { line.cancel() }
            }
        }
    }
}

/// Uma conversa de uma linha com o computador.
private final class Call: @unchecked Sendable {
    private static let queue = DispatchQueue(label: "otto.elo")
    private let line: NWConnection
    private var done = false // só na fila acima

    private init(_ line: NWConnection) { self.line = line }
    func close() { line.cancel() }

    /// Tenta todos os endereços ao mesmo tempo e fica com o primeiro que atende.
    static func first(_ places: [String], _ port: UInt16, _ patience: Double) async throws -> Call {
        let tcp = NWProtocolTCP.Options()
        tcp.connectionTimeout = Int(patience.rounded(.up))
        let lines = places.map { place in
            let how = NWParameters(tls: nil, tcp: tcp)
            how.prohibitedInterfaceTypes = [.cellular] // fora de casa não há a quem perguntar
            return NWConnection(host: NWEndpoint.Host(place), port: NWEndpoint.Port(rawValue: port)!, using: how)
        }
        return try await withCheckedThrowingContinuation { next in
            queue.async {
                var (over, left, denied) = (false, lines.count, false)
                let end = { (won: NWConnection?) in
                    guard !over else { return }
                    over = true
                    for line in lines { line.stateUpdateHandler = nil; if line !== won { line.cancel() } }
                    if let won { next.resume(returning: Call(won)) } else { next.resume(throwing: denied ? Elo.Trouble.denied : .away) }
                }
                for line in lines {
                    line.stateUpdateHandler = { state in
                        switch state {
                        case .ready: end(line)
                        case .waiting: if line.currentPath?.unsatisfiedReason == .localNetworkDenied { denied = true }
                        case .failed: left -= 1; if left == 0 { end(nil) }
                        default: break
                        }
                    }
                    line.start(queue: queue)
                }
                queue.asyncAfter(deadline: .now() + patience) { end(nil) }
            }
        }
    }

    /// Daqui em diante o computador pode ter recebido: sem resposta, ninguém sabe se ele fez.
    func trade(_ words: Data) async throws -> Data {
        try await withCheckedThrowingContinuation { next in
            Self.queue.async { [self] in
                let end = { [self] (got: Data?) in
                    guard !done else { return }
                    done = true
                    if let got { next.resume(returning: got) } else { next.resume(throwing: Elo.Trouble.lost) }
                }
                line.send(content: words, completion: .contentProcessed { if $0 != nil { end(nil) } })
                read(Data(), end)
                Self.queue.asyncAfter(deadline: .now() + 20) { end(nil) }
            }
        }
    }

    private func read(_ before: Data, _ end: @escaping (Data?) -> Void) {
        line.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [self] piece, _, over, error in
            let all = before + (piece ?? Data())
            if let at = all.firstIndex(of: 10) { return end(all[..<at]) }
            if over || error != nil || all.count > 500_000 { return end(nil) }
            read(all, end)
        }
    }
}
