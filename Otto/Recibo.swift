import AVFoundation
import PhotosUI
import SwiftUI
import Vision
import VisionKit

/// Lê uma nota de papel, no próprio iPhone, devolvendo cada linha do papel numa linha do texto: "TOTAL" e o valor ficam longe um do outro.
enum Recibo {
    static func read(_ data: Data) async -> String {
        await Task.detached(priority: .userInitiated) {
            let small = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 4000] as CFDictionary
            guard let source = CGImageSourceCreateWithData(data as CFData, nil), let image = CGImageSourceCreateThumbnailAtIndex(source, 0, small) else { return "" }
            let words = VNRecognizeTextRequest()
            words.recognitionLevel = .accurate
            words.recognitionLanguages = ["pt-BR"]
            words.usesLanguageCorrection = false // ela troca números por palavras
            try? VNImageRequestHandler(cgImage: image).perform([words])
            let pieces = (words.results ?? []).compactMap { one in one.topCandidates(1).first.map { (box: one.boundingBox, text: $0.string) } }
            var rows: [[(box: CGRect, text: String)]] = []
            for piece in pieces.sorted(by: { $0.box.midY > $1.box.midY }) {
                if let near = rows.last?.last, abs(near.box.midY - piece.box.midY) < min(near.box.height, piece.box.height) * 0.6 { rows[rows.count - 1].append(piece) } else { rows.append([piece]) }
            }
            return rows.map { $0.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined(separator: "  ") }.joined(separator: "\n")
        }.value
    }
}

/// A câmera que acha o papel sozinha. Sem câmera, ou sem permissão, uma foto já tirada.
struct FotoDaNota: ViewModifier {
    @Bindable var otto: Otto
    @State private var picked: PhotosPickerItem?
    private var scans: Bool { VNDocumentCameraViewController.isSupported && AVCaptureDevice.authorizationStatus(for: .video) != .denied }

    func body(content: Content) -> some View {
        content
            .fullScreenCover(isPresented: Binding { otto.camera && scans } set: { otto.camera = $0 }) {
                Scanner { photos in
                    otto.camera = false
                    otto.receipt(photos)
                }
                .ignoresSafeArea()
            }
            .photosPicker(isPresented: Binding { otto.camera && !scans } set: { otto.camera = $0 }, selection: $picked, matching: .images)
            .onChange(of: picked) {
                guard let one = picked else { return }
                picked = nil
                Task { if let data = try? await one.loadTransferable(type: Data.self) { otto.receipt([data]) } }
            }
    }
}

private struct Scanner: UIViewControllerRepresentable {
    let done: ([Data]) -> Void
    func makeCoordinator() -> Hand { Hand(done) }
    func updateUIViewController(_: VNDocumentCameraViewController, context _: Context) {}
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let camera = VNDocumentCameraViewController()
        camera.delegate = context.coordinator
        return camera
    }

    @MainActor final class Hand: NSObject, @preconcurrency VNDocumentCameraViewControllerDelegate {
        let done: ([Data]) -> Void
        init(_ done: @escaping ([Data]) -> Void) { self.done = done }
        func documentCameraViewController(_: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            done((0 ..< min(scan.pageCount, 5)).compactMap { scan.imageOfPage(at: $0).jpegData(compressionQuality: 0.9) })
        }
        func documentCameraViewControllerDidCancel(_: VNDocumentCameraViewController) { done([]) }
        func documentCameraViewController(_: VNDocumentCameraViewController, didFailWithError _: Error) { done([]) }
    }
}
