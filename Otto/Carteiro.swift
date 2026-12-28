import CoreTransferable
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Leva e traz arquivos entre este iPhone e o Otto do computador, em pedaços, pela mesma ligação cifrada (src/main/courier.js).
/// O que vem fica em Documentos, à vista no app Arquivos; o que vai cai em Downloads, lá.
@MainActor @Observable final class Carteiro {
    struct Going: Equatable { var name: String; var part: Double; var up: Bool }
    struct Paper: Identifiable, Equatable {
        var url: URL
        var size: Int
        var at: Date
        var id: String { url.lastPathComponent }
    }
    struct Trouble: Error { var say: String }

    private(set) var going: Going?
    private(set) var papers: [Paper] = []
    @ObservationIgnored var tell: (Reply) -> Void = { _ in }
    @ObservationIgnored private let elo: Elo
    @ObservationIgnored private var watching: Task<Void, Never>?
    @ObservationIgnored private var busy = false
    @ObservationIgnored private var refused = Set<String>() // não coube ou falhou: não tenta o mesmo sem parar

    private static let piece = 192 * 1024 // o mesmo PIECE de courier.js
    private static let most = 2 << 30
    private static let home = URL.documentsDirectory

    init(_ elo: Elo) {
        self.elo = elo
        list()
    }

    // ---------- o que já está aqui ----------
    func list() {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .addedToDirectoryDateKey, .creationDateKey, .isRegularFileKey]
        let all = (try? FileManager.default.contentsOfDirectory(at: Self.home, includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles)) ?? []
        papers = all.compactMap { url in
            guard let about = try? url.resourceValues(forKeys: keys), about.isRegularFile == true else { return nil }
            return Paper(url: url, size: about.fileSize ?? 0, at: about.addedToDirectoryDate ?? about.creationDate ?? .distantPast)
        }.sorted { $0.at > $1.at }
    }

    func remove(_ paper: Paper) {
        try? FileManager.default.removeItem(at: paper.url)
        list()
    }

    // ---------- do computador para cá ----------
    /// Com o Otto na frente, pergunta de tempos em tempos se há algo para buscar. Sem o computador por perto, pergunta menos.
    func watch(_ on: Bool) {
        watching?.cancel()
        watching = nil
        guard on else { return }
        refused = []
        list()
        watching = Task {
            while !Task.isCancelled {
                let near = elo.link == nil ? false : await fetch()
                try? await Task.sleep(for: .seconds(near ? 6 : 25))
            }
        }
    }

    private struct Ask: Encodable { var `do`: String; var id: String?; var name: String?; var size: Int?; var at: Int?; var data: String? }
    private struct Got: Decodable {
        struct One: Decodable { var id: String; var name: String; var size: Int }
        var ok: Bool
        var say: String?
        var files: [One]?
        var data: String?
        var at: Int?
        var done: Bool?
    }

    /// Repetir o mesmo pedaço não estraga nada, nem lá nem aqui: por isso ele pode insistir.
    private func talk(_ ask: Ask, tries: Int = 4) async throws -> Got {
        let json = String(decoding: try JSONEncoder().encode(ask), as: UTF8.self)
        for turn in 1 ... tries {
            do { return try JSONDecoder().decode(Got.self, from: Data(try await elo.say(json).utf8)) } catch {
                if Task.isCancelled { throw CancellationError() }
                if turn < tries { try? await Task.sleep(for: .seconds(Double(turn))) }
            }
        }
        throw Trouble(say: "Perdi o computador no meio do caminho. Veja se os dois estão no mesmo Wi-Fi.")
    }

    /// true: o computador respondeu.
    private func fetch() async -> Bool {
        guard !busy else { return true }
        guard let files = try? await talk(Ask(do: "files"), tries: 1).files else { return false }
        for one in files where !refused.contains(one.id) && !busy && !Task.isCancelled {
            busy = true
            let more = UIApplication.shared.beginBackgroundTask()
            do {
                let name = try await bring(one)
                tell(Reply(ok: true, say: "Chegou do computador: \(name). Está em Minhas coisas."))
            } catch is CancellationError {} catch {
                refused.insert(one.id)
                tell(Reply(ok: false, say: (error as? Trouble)?.say ?? "Não consegui guardar \(one.name). Veja se há espaço no iPhone."))
            }
            (going, busy) = (nil, false)
            UIApplication.shared.endBackgroundTask(more)
        }
        return true
    }

    private func bring(_ one: Got.One) async throws -> String {
        var known = UserDefaults.standard.stringArray(forKey: "recebidos") ?? []
        // Já está aqui, e só o aviso não chegou lá.
        if known.contains(one.id) {
            _ = try await talk(Ask(do: "got", id: one.id))
            return one.name
        }
        guard one.size >= 0, one.size <= Self.most, UUID(uuidString: one.id) != nil else { throw Trouble(say: "Não entendi o arquivo que veio do computador.") }
        // O que parou no meio continua de onde estava.
        let part = URL.cachesDirectory.appending(path: "\(one.id).parte")
        if !FileManager.default.fileExists(atPath: part.path) { try Data().write(to: part) }
        let file = try FileHandle(forWritingTo: part)
        defer { try? file.close() }
        var at = Int(try file.seekToEnd())
        if at > one.size { try file.truncate(atOffset: 0); at = 0 }
        while at < one.size {
            try Task.checkCancellation()
            going = Going(name: one.name, part: Double(at) / Double(one.size), up: false)
            let got = try await talk(Ask(do: "file", id: one.id, at: at))
            guard got.ok, let data = got.data.flatMap({ Data(base64Encoded: $0) }), !data.isEmpty, at + data.count <= one.size else {
                try? FileManager.default.removeItem(at: part)
                throw Trouble(say: got.say ?? "O arquivo não veio inteiro. Mande de novo.")
            }
            try file.write(contentsOf: data)
            at += data.count
        }
        let place = Self.free(one.name)
        try FileManager.default.moveItem(at: part, to: place)
        known.append(one.id)
        UserDefaults.standard.set(Array(known.suffix(60)), forKey: "recebidos")
        list()
        _ = try? await talk(Ask(do: "got", id: one.id))
        return place.lastPathComponent
    }

    /// Um nome sem pasta dentro, e que não troca nenhum arquivo que já esteja aqui.
    private static func free(_ name: String) -> URL {
        var clean = name.replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: ":", with: "_").trimmingCharacters(in: .whitespacesAndNewlines)
        while clean.hasPrefix(".") { clean.removeFirst() }
        if clean.isEmpty { clean = "arquivo" }
        let (stem, end) = ((clean as NSString).deletingPathExtension, (clean as NSString).pathExtension)
        var place = home.appending(path: clean)
        var n = 2
        while FileManager.default.fileExists(atPath: place.path) {
            place = home.appending(path: "\(stem) (\(n))" + (end.isEmpty ? "" : ".\(end)"))
            n += 1
        }
        return place
    }

    // ---------- daqui para o computador ----------
    func send(_ files: [URL]) async -> Reply {
        guard elo.link != nil else { return Reply(ok: false, say: "Ainda não estou ligado ao computador. No Otto dele, abra os ajustes, toque em Ligar em “Otto do iPhone” e aponte a câmera para o código.") }
        guard !files.isEmpty else { return Reply(ok: false, say: "Não consegui abrir o que você escolheu. Tente de novo.") }
        while busy { try? await Task.sleep(for: .milliseconds(200)) }
        busy = true
        let more = UIApplication.shared.beginBackgroundTask()
        defer {
            (going, busy) = (nil, false)
            UIApplication.shared.endBackgroundTask(more)
        }
        for (i, url) in files.enumerated() {
            do { try await put(url) } catch {
                let before = i > 0 ? "\(i) de \(files.count) chegaram. " : ""
                return Reply(ok: false, say: before + ((error as? Trouble)?.say ?? "Não consegui ler \(url.lastPathComponent)."))
            }
        }
        return Reply(ok: true, say: files.count == 1 ? "Chegou no computador, em Downloads." : "Os \(files.count) chegaram no computador, em Downloads.")
    }

    private func put(_ url: URL) async throws {
        let lent = url.startAccessingSecurityScopedResource()
        defer { if lent { url.stopAccessingSecurityScopedResource() } }
        let about = try url.resourceValues(forKeys: [.isDirectoryKey])
        guard about.isDirectory != true else { throw Trouble(say: "Pasta inteira não vai. Mande os arquivos dela.") }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let size = Int(try file.seekToEnd())
        guard size <= Self.most else { throw Trouble(say: "\(url.lastPathComponent) é grande demais. O limite é 2 GB.") }
        let (id, name) = (UUID().uuidString, url.lastPathComponent)
        var at = 0
        repeat {
            going = Going(name: name, part: size == 0 ? 1 : Double(at) / Double(size), up: true)
            try file.seek(toOffset: UInt64(at))
            let data = try file.read(upToCount: Self.piece) ?? Data()
            let got = try await talk(Ask(do: "put", id: id, name: name, size: size, at: at, data: data.base64EncodedString()))
            guard got.ok, let next = got.at, next > at || size == 0 else { throw Trouble(say: got.say ?? "O computador não aceitou o arquivo.") }
            at = next
            if got.done == true { return }
        } while at < size
    }
}

/// Uma foto ou um vídeo escolhido, como arquivo: um vídeo grande não cabe na memória.
struct Anexo: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .item) { got in
            let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let place = folder.appending(path: got.file.lastPathComponent)
            try FileManager.default.copyItem(at: got.file, to: place)
            return Self(url: place)
        }
    }
}

/// Escolher o que vai para o computador: das Fotos ou do app Arquivos.
struct Escolher: ViewModifier {
    @Bindable var otto: Otto
    @State private var picked: [PhotosPickerItem] = []

    func body(content: Content) -> some View {
        content
            .photosPicker(isPresented: Binding { otto.pick == .photo } set: { if !$0, otto.pick == .photo { otto.pick = nil } }, selection: $picked, maxSelectionCount: 20, matching: .any(of: [.images, .videos]), preferredItemEncoding: .compatible)
            .fileImporter(isPresented: Binding { otto.pick == .file } set: { if !$0, otto.pick == .file { otto.pick = nil } }, allowedContentTypes: [.item], allowsMultipleSelection: true) { got in
                if case let .success(files) = got, !files.isEmpty { otto.deliver(files) }
            }
            .onChange(of: picked) {
                guard !picked.isEmpty else { return }
                let items = picked
                picked = []
                otto.deliver {
                    var files: [URL] = []
                    for one in items { if let file = try? await one.loadTransferable(type: Anexo.self) { files.append(file.url) } }
                    return files
                }
            }
    }
}

/// O arquivo que está indo ou vindo agora.
struct NoCaminho: View {
    let going: Carteiro.Going
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text((going.up ? "Mandando " : "Recebendo ") + going.name).font(.system(size: 15, weight: .medium, design: .rounded)).lineLimit(1).truncationMode(.middle)
            ProgressView(value: going.part).tint(.white)
        }
        .padding(.horizontal, 18)
        .frame(height: 54)
        .background(.black.opacity(0.35), in: .capsule)
        .accessibilityElement(children: .combine)
    }
}
