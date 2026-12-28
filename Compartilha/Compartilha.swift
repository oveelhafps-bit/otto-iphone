import SwiftUI
import UniformTypeIdentifiers

/// "É golpe?" na folha de compartilhar: recebe uma mensagem, um link ou um print, e responde ali mesmo.
final class Compartilha: UIViewController {
    private let golpe = Golpe()

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .dark
        let screen = UIHostingController(rootView: Folha(golpe: golpe, close: { [weak self] in self?.extensionContext?.completeRequest(returningItems: nil) }, again: { [weak self] in self?.check() }))
        addChild(screen)
        screen.view.frame = view.bounds
        screen.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(screen.view)
        screen.didMove(toParent: self)
        check()
    }

    private func check() {
        Task { golpe.check(await received()) }
    }

    private func received() async -> Golpe.Source {
        let items = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []
        let files = items.flatMap { $0.attachments ?? [] }
        if let image = files.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }), let data = await data(image) { return .image(data) }
        var parts: [String] = []
        for file in files {
            if file.canLoadObject(ofClass: URL.self), let url = await object(file, URL.self) { if !url.isFileURL { parts.append(url.absoluteString) } }
            else if file.canLoadObject(ofClass: String.self), let text = await object(file, String.self) { parts.append(text) }
        }
        if parts.isEmpty { parts = items.compactMap { $0.attributedContentText?.string } }
        let text = parts.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? .text(" ") : .text(text.precomposedStringWithCanonicalMapping)
    }

    private func data(_ file: NSItemProvider) async -> Data? {
        await withCheckedContinuation { next in _ = file.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in next.resume(returning: data) } }
    }

    private func object<T: _ObjectiveCBridgeable & Sendable>(_ file: NSItemProvider, _ type: T.Type) async -> T? where T._ObjectiveCType: NSItemProviderReading {
        await withCheckedContinuation { next in _ = file.loadObject(ofClass: type) { value, _ in next.resume(returning: value) } }
    }
}

private struct Folha: View {
    let golpe: Golpe
    let close: () -> Void
    let again: () -> Void
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("É golpe?").font(.system(size: 17, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.6))
                Spacer()
                Button("Fechar", action: close).font(.system(size: 17, weight: .semibold, design: .rounded)).tint(.white)
            }
            .padding(.horizontal, 24).padding(.top, 20)
            GolpeView(golpe: golpe, again: again)
        }
        .foregroundStyle(.white)
        .background(.black)
    }
}
