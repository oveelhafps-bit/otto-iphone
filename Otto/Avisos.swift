import ActivityKit
import UIKit
import UserNotifications

/// Põe na ilha o que está acontecendo, e deixa marcado o aviso com som. Quem garante a hora é o aviso: a ilha não toca.
@MainActor final class Avisos: NSObject, UNUserNotificationCenterDelegate {
    var act: (_ name: String, _ id: String, _ label: String) async -> Void = { _, _, _ in }
    var week: () -> Void = {}
    private var back: Task<Void, Never>?
    private var rain: Sky.Rain?
    private let center = UNUserNotificationCenter.current()

    private static let near: TimeInterval = 4 * 3600 // o que falta mais que isto ainda não vai para a ilha
    private static let late: TimeInterval = 15 * 60 // e por quanto tempo ela mostra o que já tocou
    private static var nap: TimeInterval { // sem ninguém falar com ele, cochila
        #if targetEnvironment(simulator)
        let short = UserDefaults.standard.double(forKey: "soneca")
        if short > 0 { return short }
        #endif
        return 20 * 60
    }

    func begin() {
        center.delegate = self
        center.setNotificationCategories([UNNotificationCategory(identifier: "timer", actions: [UNNotificationAction(identifier: "again", title: "Em 10 min"), UNNotificationAction(identifier: "done", title: "Feito")], intentIdentifiers: [])])
    }

    /// O alarme basta para o que toca logo; o resto precisa das notificações. Cada pergunta só quando faz falta.
    func mayWarn(_ timers: [Things.Clock]) async {
        let alarm = timers.contains(where: Self.soon) ? await Alarme.mayRing() : false
        if !alarm || !timers.allSatisfy(Self.soon) { _ = try? await center.requestAuthorization(options: [.alert, .sound]) }
    }

    private static func soon(_ timer: Things.Clock) -> Bool { timer.left != nil || (timer.end ?? .now).timeIntervalSinceNow < near }

    private func live(_ id: String) -> Activity<NaIlha>? {
        Activity<NaIlha>.activities.first { $0.attributes.id == id && ($0.activityState == .active || $0.activityState == .stale) }
    }

    // ---------- timers ----------
    func sync(_ things: Things, stay: Bool) async {
        await ring(things.timers)
        let now = Date.now
        let look = (things.creature ?? "pill", things.color)
        let shown = things.timers.filter { $0.left != nil || ($0.end ?? now).timeIntervalSince(now) < Self.near }
        for timer in shown {
            let start = timer.createdAt.map { Date(timeIntervalSince1970: $0 / 1000) } ?? now
            let state = NaIlha.ContentState(scene: .timer, title: Self.name(timer.label), start: start, end: timer.end, left: timer.left.map { $0 / 1000 }, creature: look.0, color: look.1)
            await put(timer.id, state, stale: timer.end)
        }
        var ringing = false
        for one in Activity<NaIlha>.activities where one.attributes.id != NaIlha.otto && !shown.contains(where: { $0.id == one.attributes.id }) {
            if let end = one.content.state.end, one.content.state.left == nil, end <= now, now.timeIntervalSince(end) < Self.late { ringing = true } else { await one.end(nil, dismissalPolicy: .immediate) }
        }
        if stay, shown.isEmpty, !ringing {
            if back == nil { await put(NaIlha.otto, home(look), stale: rain?.end ?? now.addingTimeInterval(Self.nap)) }
        } else if back == nil { await live(NaIlha.otto)?.end(nil, dismissalPolicy: .immediate) }
    }

    func close(_ id: String) async { await live(id)?.end(nil, dismissalPolicy: .immediate) }

    /// Uma resposta na ilha por uns segundos, com os botões dela.
    func show(_ reply: Reply, _ things: Things, then: @escaping () async -> Void) async {
        let look = (things.creature ?? "pill", things.color)
        let title = reply.title.isEmpty ? reply.say : reply.title
        back?.cancel()
        await put(NaIlha.otto, .init(scene: .reply, title: title, text: reply.title.isEmpty ? "" : reply.text, buttons: Array(reply.buttons.prefix(2)), creature: look.0, color: look.1), stale: nil)
        let hold = UIApplication.shared.beginBackgroundTask()
        back = Task {
            try? await Task.sleep(for: .seconds(20))
            if !Task.isCancelled {
                back = nil
                await then()
            }
            UIApplication.shared.endBackgroundTask(hold)
        }
    }

    private func home(_ look: (String, String)) -> NaIlha.ContentState {
        if let rain, rain.end <= .now { self.rain = nil }
        return .init(scene: .home, title: rain?.say ?? "Otto", text: "Toque para falar comigo", end: rain?.end, creature: look.0, color: look.1, rain: rain != nil)
    }

    // ---------- chuva e bom dia ----------
    func mayTell() async { _ = try? await center.requestAuthorization(options: [.alert, .sound]) }

    /// Deixa marcados os avisos do céu. Sem previsão nova, os que já estavam marcados continuam valendo.
    func foresee(_ sky: Sky?, rainy: Bool, morning: Bool) async {
        rain = rainy ? sky?.rain : nil
        if (rainy || morning), sky?.fresh != true { return }
        let old = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("dia-") || $0 == "chuva" }
        center.removePendingNotificationRequests(withIdentifiers: old)
        if morning { for (i, one) in (sky?.mornings ?? []).enumerated() { await mark("dia-\(i)", one.title, one.text, one.at) } }
        guard rainy, let rain, let warn = rain.warn else { return }
        // A mesma chuva, atrasada pela previsão nova, não é notícia de novo.
        let told = UserDefaults.standard.double(forKey: "chuvaAvisada") * 1000
        if told > 0, told < Date.now.timeIntervalSince1970 * 1000, warn - told < 6 * 3_600_000 { return }
        UserDefaults.standard.set(warn / 1000, forKey: "chuvaAvisada")
        await mark("chuva", rain.title, rain.text, warn)
    }

    /// No domingo às 18h, só o convite: os valores aparecem com o Otto aberto.
    func weekly(_ on: Bool) async {
        center.removePendingNotificationRequests(withIdentifiers: ["semana"])
        guard on else { return }
        await mayTell()
        let content = UNMutableNotificationContent()
        (content.title, content.body, content.sound) = ("O resumo da sua semana", "Quanto foi, com o quê, e quem ainda te deve.", .default)
        try? await center.add(UNNotificationRequest(identifier: "semana", content: content, trigger: UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 18, weekday: 1), repeats: true)))
    }

    private func mark(_ id: String, _ title: String, _ text: String, _ at: Double) async {
        let left = at / 1000 - Date.now.timeIntervalSince1970
        guard left > 1 else { return }
        let content = UNMutableNotificationContent()
        (content.title, content.body, content.sound) = (title, text, .default)
        #if targetEnvironment(simulator)
        print("aviso:", id, Int(left), title, text)
        #endif
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: left, repeats: false)))
    }

    private func put(_ id: String, _ state: NaIlha.ContentState, stale: Date?) async {
        let content = ActivityContent(state: state, staleDate: stale, relevanceScore: state.scene == .home ? 0 : 50)
        if let one = live(id) {
            // Voltou alguém: ele acorda, e a soneca recomeça a contar.
            if one.content.state != state || (state.scene == .home && one.activityState == .stale) { await one.update(content) }
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            do { _ = try Activity.request(attributes: NaIlha(id: id), content: content) } catch { print("ilha:", error) } // cheia ou desligada: o aviso com som continua valendo
        }
    }

    // ---------- o aviso com som ----------
    private func ring(_ timers: [Things.Clock]) async {
        let ahead = timers.filter { ($0.end ?? .distantPast) > .now }
        let alarms = Alarme.ready ? ahead.filter(Self.soon) : []
        let refused = await Alarme.set(alarms).map(\.id)
        let wanted = ahead.filter { one in refused.contains(one.id) || !alarms.contains { $0.id == one.id } }
        let have = await center.pendingNotificationRequests()
        let old = have.map(\.identifier).filter { id in !wanted.contains { "timer-\($0.id)" == id } }
        center.removePendingNotificationRequests(withIdentifiers: old)
        for timer in wanted {
            guard let end = timer.end else { continue }
            let known = have.first { $0.identifier == "timer-\(timer.id)" }?.content.userInfo["end"] as? Double
            if known == end.timeIntervalSince1970 { continue }
            let content = UNMutableNotificationContent()
            let name = Self.name(timer.label)
            content.title = name.isEmpty ? "Acabou o tempo" : name
            content.body = name.isEmpty ? "O timer terminou." : "Deu a hora."
            content.sound = .default
            content.categoryIdentifier = "timer"
            content.userInfo = ["end": end.timeIntervalSince1970, "id": timer.id, "label": timer.label ?? ""]
            let when = UNTimeIntervalNotificationTrigger(timeInterval: max(1, end.timeIntervalSinceNow), repeats: false)
            try? await center.add(UNNotificationRequest(identifier: "timer-\(timer.id)", content: content, trigger: when))
        }
    }

    static func name(_ label: String?) -> String {
        guard var name = label, !name.isEmpty else { return "" }
        for article in ["o ", "a ", "os ", "as "] where name.lowercased().hasPrefix(article) && name.count > article.count + 1 {
            name.removeFirst(article.count) // "timer para o macarrão"
            break
        }
        return name.prefix(1).uppercased() + name.dropFirst()
    }

    nonisolated func userNotificationCenter(_: UNUserNotificationCenter, willPresent _: UNNotification) async -> UNNotificationPresentationOptions { [.sound, .banner] }
    nonisolated func userNotificationCenter(_: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        if response.notification.request.identifier == "semana", response.actionIdentifier == UNNotificationDefaultActionIdentifier { return await week() }
        let info = response.notification.request.content.userInfo
        guard ["again", "done"].contains(response.actionIdentifier), let id = info["id"] as? String else { return }
        await act(response.actionIdentifier, id, info["label"] as? String ?? "")
    }
}
