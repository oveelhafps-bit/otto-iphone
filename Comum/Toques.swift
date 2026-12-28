import AppIntents

/// Por onde os botões da ilha chegam ao app. Só o app preenche: estes toques sempre rodam no processo dele.
@MainActor enum Casa {
    static var act: ((_ name: String, _ id: String, _ label: String) async -> Void)?
    static var choose: ((_ id: String) async -> Void)?
    static var listen: (() -> Void)?

    /// O toque pode ter acabado de acordar o app.
    static func ready() async {
        for _ in 0 ..< 40 where act == nil { try? await Task.sleep(for: .milliseconds(75)) }
    }
}

struct TimerIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Mexer no timer do Otto"
    static let isDiscoverable = false
    @Parameter(title: "Ação") var action: String
    @Parameter(title: "Timer") var timer: String
    @Parameter(title: "Nome") var label: String
    init() {}
    init(_ action: String, _ timer: String, _ label: String) {
        self.action = action
        self.timer = timer
        self.label = label
    }

    func perform() async throws -> some IntentResult {
        await Casa.ready()
        await Casa.act?(action, timer, label)
        return .result()
    }
}

struct ChoiceIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Responder ao Otto"
    static let isDiscoverable = false
    @Parameter(title: "Botão") var choice: String
    init() {}
    init(_ choice: String) { self.choice = choice }

    func perform() async throws -> some IntentResult {
        await Casa.ready()
        await Casa.choose?(choice)
        return .result()
    }
}

/// O botão de Ação, a Central de Controle e a Siri: abre o Otto já ouvindo.
struct FalarIntent: AppIntent {
    static let title: LocalizedStringResource = "Falar com o Otto"
    static let description = IntentDescription("Abre o Otto já ouvindo.")
    static let openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        await Casa.ready()
        await MainActor.run { Casa.listen?() }
        return .result()
    }
}
