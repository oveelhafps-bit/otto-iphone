import AVFoundation
import Speech

/// O microfone: abre quando a pessoa chama e fecha sozinho quando ela termina de falar. Nenhum som é guardado.
@MainActor final class Escuta {
    enum Trouble: Error { case denied, broken(String) }

    var heard: (String) -> Void = { _ in }
    var level: (Double) -> Void = { _ in }

    private let ear = SFSpeechRecognizer(locale: Locale(identifier: "pt-BR"))
    private var engine: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var text = ""
    private var last = Date.now
    private var over = false

    private static let pause = 1.7 // o silêncio que encerra o pedido
    private static let empty = 7.0 // e quanto se espera a primeira palavra

    /// Ouve um pedido inteiro. Vazio: ninguém falou.
    func listen() async throws -> String {
        guard await Self.allowed() else { throw Trouble.denied }
        guard let ear, ear.isAvailable else { throw Trouble.broken("reconhecimento") }
        close()
        (text, last, over) = ("", .now, false)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.duckOthers, .defaultToSpeaker, .allowBluetoothHFP])
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        request.requiresOnDeviceRecognition = ear.supportsOnDeviceRecognition
        request.contextualStrings = ["Otto", "timer", "anota", "gastei", "reais", "me lembra", "lista de compras"]
        self.request = request

        // Só agora: um motor criado antes de a gravação estar liberada fica sem entrada de som.
        let engine = AVAudioEngine()
        self.engine = engine
        let format = engine.inputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            close()
            throw Trouble.broken("sem entrada de som")
        }
        Self.tap(engine.inputNode, format, request) { [weak self] loud in Task { @MainActor in self?.level(loud) } }
        engine.prepare()
        do { try engine.start() } catch {
            close()
            throw error
        }
        task = Self.recognize(ear, request) { [weak self] words, done in
            Task { @MainActor in self?.got(words, done) }
        }

        while !over, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(120))
            if Date.now.timeIntervalSince(last) > (text.isEmpty ? Self.empty : Self.pause) { break }
        }
        let said = Task.isCancelled ? "" : text
        close()
        return said
    }

    /// Tocou de novo: o que já foi dito vale.
    func finish() { over = true }

    private func got(_ words: String?, _ done: Bool) {
        guard request != nil else { return }
        if let words, words != text, !words.isEmpty {
            (text, last) = (words, .now)
            heard(words)
        }
        if done { over = true }
    }

    private func close() {
        if let engine {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
        }
        engine = nil
        request?.endAudio()
        task?.cancel()
        (request, task) = (nil, nil)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // Estes rodam na linha do som, e por isso não são da tela.
    private nonisolated static func tap(_ node: AVAudioInputNode, _ format: AVAudioFormat, _ request: SFSpeechAudioBufferRecognitionRequest, _ level: @escaping @Sendable (Double) -> Void) {
        node.installTap(onBus: 0, bufferSize: 2048, format: format) { buffer, _ in
            request.append(buffer)
            guard let wave = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
            var sum: Float = 0
            for i in 0 ..< Int(buffer.frameLength) { sum += wave[i] * wave[i] }
            let decibels = 10 * log10(sum / Float(buffer.frameLength) + 1e-9)
            level(Double(min(1, max(0, (decibels + 50) / 35))))
        }
    }

    private nonisolated static func recognize(_ ear: SFSpeechRecognizer, _ request: SFSpeechRecognitionRequest, _ got: @escaping @Sendable (String?, Bool) -> Void) -> SFSpeechRecognitionTask {
        ear.recognitionTask(with: request) { result, error in got(result?.bestTranscription.formattedString, error != nil || result?.isFinal == true) }
    }

    private nonisolated static func allowed() async -> Bool {
        guard await AVAudioApplication.requestRecordPermission() else { return false }
        return await withCheckedContinuation { next in SFSpeechRecognizer.requestAuthorization { next.resume(returning: $0 == .authorized) } }
    }
}

/// A voz dele.
@MainActor final class Fala {
    private let mouth = AVSpeechSynthesizer()
    private lazy var voice = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "pt-BR" }.max { $0.quality.rawValue < $1.quality.rawValue }

    func say(_ text: String) {
        stop()
        let line = AVSpeechUtterance(string: text)
        line.voice = voice
        mouth.usesApplicationAudioSession = false
        mouth.speak(line)
    }

    func stop() { mouth.stopSpeaking(at: .immediate) }
}
