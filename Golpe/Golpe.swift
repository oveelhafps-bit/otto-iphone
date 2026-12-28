import SwiftUI
import Vision
import WebKit

/// "É golpe?" no iPhone: uma página escondida abre o site do É golpe?, e quem julga é o motor dele, aqui mesmo no aparelho.
/// A letra de um print quem lê é o iPhone. O que é conferido não sai daqui nem fica guardado.
@MainActor @Observable final class Golpe {
    enum Source: Equatable { case text(String), image(Data), nothing }
    enum Step { case reading, judging, done(Sentence), trouble(String), empty }

    private(set) var step = Step.empty
    private(set) var quote = ""
    @ObservationIgnored let page = GolpePage()
    @ObservationIgnored private var working: Task<Void, Never>?

    func check(_ source: Source, then: @escaping (Sentence) -> Void = { _ in }) {
        working?.cancel()
        working = Task {
            var text = ""
            switch source {
            case .nothing: step = .empty; return
            case let .text(given): text = given
            case let .image(data):
                step = .reading
                text = await Letras.read(data)
                if Task.isCancelled { return }
                if text.isEmpty { step = .trouble("Não achei texto nessa imagem. Mande um print em que a mensagem apareça inteira."); return }
            }
            quote = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            step = .judging
            do {
                let got = try await page.judge(text)
                if Task.isCancelled { return }
                step = .done(got)
                then(got)
            } catch {
                if !Task.isCancelled { step = .trouble((error as? GolpePage.Trouble)?.say ?? "O É golpe? não abriu. Confira a internet e tente de novo.") }
            }
        }
    }

    /// A resposta da pessoa decidiu, ou trouxe mais uma pergunta.
    func answer(_ next: Sentence) { step = .done(next) }
}

/// O que o motor disse (src/main/myapps/scam.js). Na raiz e em cada resposta vem um veredito, ou mais uma pergunta.
struct Sentence: Decodable {
    struct Reason: Decodable { var title: String; var why: String }
    struct Fact: Decodable { var label: String; var value: String }
    struct Choice: Decodable { var label: String; var then: Sentence }
    struct Doubt: Decodable { var ask: String; var choices: [Choice] }
    var error: String?
    var level: String?
    var title: String?
    var line: String?
    var heading: String?
    var reasons: [Reason]?
    var facts: [Fact]?
    var steps: [String]?
    var note: String?
    var doubt: Doubt?
    var ask: String?
    var choices: [Choice]?

    var bad: Bool { level == "alto" }
    var question: Doubt? { doubt ?? choices.map { Doubt(ask: ask ?? "", choices: $0) } }
}

/// A página escondida. Dela só saem pedidos de arquivos do próprio É golpe?.
@MainActor final class GolpePage: NSObject, WKNavigationDelegate {
    struct Trouble: Error { var say: String }
    static let site = URL(string: "https://oveelhafps-bit.github.io/e-golpe/")!

    let view: WKWebView
    private var opening: CheckedContinuation<Void, Error>?
    private var open = false

    override init() {
        let how = WKWebViewConfiguration()
        how.mediaTypesRequiringUserActionForPlayback = .all
        view = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 700), configuration: how)
        super.init()
        view.navigationDelegate = self
    }

    func judge(_ text: String) async throws -> Sentence {
        if !open { try await load() }
        guard let file = Bundle.main.url(forResource: "golpe", withExtension: "js"), let code = try? String(contentsOf: file, encoding: .utf8) else { throw Trouble(say: "Faltou uma parte do Otto. Instale de novo.") }
        let got = try await withThrowingTaskGroup(of: String?.self) { race in
            race.addTask { @MainActor [view] in try await view.callAsyncJavaScript("\(code)\nreturn await globalThis.ottoGolpe(text);", arguments: ["text": text], contentWorld: .page) as? String }
            race.addTask { try await Task.sleep(for: .seconds(20)); throw Trouble(say: "O É golpe? não respondeu. Tente de novo.") }
            defer { race.cancelAll() }
            return try await race.next() ?? nil
        }
        guard let got, let sentence = try? JSONDecoder().decode(Sentence.self, from: Data(got.utf8)) else { throw Trouble(say: "O É golpe? mudou por dentro e ainda não entendo a resposta.") }
        if let error = sentence.error { throw Trouble(say: error) }
        return sentence
    }

    private func load() async throws {
        let rules = """
        [{"trigger":{"url-filter":".*"},"action":{"type":"block"}},
         {"trigger":{"url-filter":"^https://oveelhafps-bit\\\\.github\\\\.io/e-golpe/"},"action":{"type":"ignore-previous-rules"}}]
        """
        // Sem a trava, melhor não conferir do que deixar a página falar com alguém.
        guard let wall = try await WKContentRuleListStore.default().compileContentRuleList(forIdentifier: "golpe", encodedContentRuleList: rules) else { throw Trouble(say: "O É golpe? não abriu. Tente de novo.") }
        view.configuration.userContentController.removeAllContentRuleLists()
        view.configuration.userContentController.add(wall)
        try await withCheckedThrowingContinuation { next in
            opening = next
            view.load(URLRequest(url: Self.site.appending(queryItems: [URLQueryItem(name: "sem3d", value: nil)]), timeoutInterval: 15))
            Task { try? await Task.sleep(for: .seconds(18)); end(Trouble(say: "O É golpe? demorou para abrir. Confira a internet e tente de novo.")) }
        }
        open = true
    }

    private func end(_ trouble: Error?) {
        guard let next = opening else { return }
        opening = nil
        if let trouble { next.resume(throwing: trouble) } else { next.resume() }
    }

    func webView(_: WKWebView, didFinish _: WKNavigation!) { end(nil) }
    func webView(_: WKWebView, didFail _: WKNavigation!, withError error: Error) { end(error) }
    func webView(_: WKWebView, didFailProvisionalNavigation _: WKNavigation!, withError error: Error) { end(error) }
    func webViewWebContentProcessDidTerminate(_: WKWebView) { open = false; end(Trouble(say: "Faltou memória para conferir. Tente de novo.")) }

    func webView(_: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        decisionHandler(action.request.url?.absoluteString.hasPrefix(Self.site.absoluteString) == true ? .allow : .cancel)
    }

    func webView(_: WKWebView, decidePolicyFor response: WKNavigationResponse, decisionHandler: @escaping @MainActor (WKNavigationResponsePolicy) -> Void) {
        let status = (response.response as? HTTPURLResponse)?.statusCode ?? 200
        decisionHandler(status < 400 ? .allow : .cancel)
    }
}

/// Lê o texto de uma imagem, no próprio iPhone. Um código de Pix ou um link em QR vale mais do que as letras em volta.
enum Letras {
    static func read(_ data: Data) async -> String {
        await Task.detached(priority: .userInitiated) {
            let small = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 3000] as CFDictionary
            guard let source = CGImageSourceCreateWithData(data as CFData, nil), let image = CGImageSourceCreateThumbnailAtIndex(source, 0, small) else { return "" }
            let (words, codes) = (VNRecognizeTextRequest(), VNDetectBarcodesRequest())
            words.recognitionLevel = .accurate
            words.recognitionLanguages = ["pt-BR", "en-US"]
            words.usesLanguageCorrection = false // ela conserta também o endereço errado, que é o que entrega o golpe
            try? VNImageRequestHandler(cgImage: image).perform([words, codes])
            if let code = codes.results?.compactMap(\.payloadStringValue).first(where: { $0.hasPrefix("000201") || $0.lowercased().hasPrefix("http") }) { return code }
            let tall = image.height > image.width * 17 / 10 // um print de celular: em cima ficam a hora e a bateria
            return (words.results ?? []).filter { !tall || $0.boundingBox.maxY < 0.955 }.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
        }.value
    }
}
