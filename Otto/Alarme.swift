import ActivityKit
import AlarmKit
import SwiftUI

/// O alarme do próprio iPhone, para o que toca logo: soa no silencioso e no Foco, e o botão dele avisa o Otto.
/// É também o que tira o timer da ilha na hora: uma ilha sozinha não sabe que o tempo acabou.
@MainActor enum Alarme {
    private struct Nada: AlarmMetadata {}
    private static var manager: AlarmManager { .shared }

    static var loud: Bool {
        get { UserDefaults.standard.object(forKey: "alarme") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "alarme") }
    }

    static var ready: Bool { loud && manager.authorizationState == .authorized }

    /// Pergunta uma vez só.
    static func mayRing() async -> Bool {
        guard loud else { return false }
        if manager.authorizationState == .notDetermined { _ = try? await manager.requestAuthorization() }
        return manager.authorizationState == .authorized
    }

    /// Deixa marcados estes, e só estes. Devolve os que o iPhone não aceitou, que ficam com a notificação.
    static func set(_ timers: [Things.Clock]) async -> [Things.Clock] {
        var refused: [Things.Clock] = []
        let wanted = Dictionary(timers.compactMap { timer in mark(timer).map { ($0, timer) } }, uniquingKeysWith: { one, _ in one })
        let have = (try? manager.alarms) ?? []
        for one in have where wanted[one.id] == nil && one.state != .alerting { try? manager.cancel(id: one.id) }
        for (id, timer) in wanted where !have.contains(where: { $0.id == id }) {
            do { try await ring(id, timer) } catch {
                print("alarme:", error)
                refused.append(timer)
            }
        }
        return refused + timers.filter { mark($0) == nil }
    }

    /// Cala o que está tocando por este timer.
    static func hush(_ timer: String) {
        for one in (try? manager.alarms) ?? [] where one.state == .alerting && one.id.uuidString.lowercased().hasPrefix(timer.lowercased()) { try? manager.stop(id: one.id) }
    }

    /// O id do alarme diz de quem ele é e a hora: mudou a hora, é outro alarme.
    private static func mark(_ timer: Things.Clock) -> UUID? {
        guard let end = timer.endsAt, timer.id.count == 8 else { return nil }
        return UUID(uuidString: "\(timer.id)-0000-4000-8000-" + String(format: "%012llx", Int64(end)))
    }

    private static func ring(_ id: UUID, _ timer: Things.Clock) async throws {
        guard let end = timer.end else { return }
        let (name, label) = (Avisos.name(timer.label), timer.label ?? "")
        let alert = AlarmPresentation.Alert(
            title: LocalizedStringResource(stringLiteral: name.isEmpty ? "Acabou o tempo" : name),
            stopButton: AlarmButton(text: "Feito", textColor: .white, systemImageName: "checkmark"),
            secondaryButton: AlarmButton(text: "Em 10 min", textColor: .white, systemImageName: "clock.arrow.circlepath"),
            secondaryButtonBehavior: .custom
        )
        let looks = AlarmAttributes<Nada>(presentation: AlarmPresentation(alert: alert), metadata: Nada(), tintColor: Color(red: 1, green: 0.72, blue: 0.3))
        _ = try await manager.schedule(id: id, configuration: .alarm(schedule: .fixed(end), attributes: looks, stopIntent: TimerIntent("done", timer.id, label), secondaryIntent: TimerIntent("again", timer.id, label), sound: .default))
    }
}
