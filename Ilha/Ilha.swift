import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main struct IlhaBundle: WidgetBundle {
    var body: some Widget {
        IlhaWidget()
        FalarControl()
    }
}

struct FalarControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "br.otto.falar") {
            ControlWidgetButton(action: FalarIntent()) { Label("Falar com o Otto", systemImage: "waveform") }
        }
        .displayName("Falar com o Otto")
        .description("Abre o Otto já ouvindo.")
    }
}

private let amber = Color(red: 1, green: 0.72, blue: 0.3)
private typealias Now = ActivityViewContext<NaIlha>

struct IlhaWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NaIlha.self) { now in
            LockScreen(now: now)
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(.white)
                .widgetURL(link(now))
        } dynamicIsland: { now in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Bicho(state: now.state, size: "grande").frame(width: 74, height: 50).padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if now.state.scene == .timer, !now.isStale { Countdown(state: now.state).font(.system(size: 34, weight: .semibold, design: .rounded)).frame(maxWidth: 130, maxHeight: 50, alignment: .trailing) }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 10) {
                        Words(now: now)
                        Buttons(now: now)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 6)
                }
            } compactLeading: {
                Bicho(state: now.state, size: "pequeno").frame(width: 34, height: 23)
            } compactTrailing: {
                Compact(now: now)
            } minimal: {
                if now.state.scene == .timer, !now.isStale { Ring(state: now.state) } else { Bicho(state: now.state, size: "pequeno").frame(width: 24, height: 20) }
            }
            .widgetURL(link(now))
            .keylineTint(now.state.scene == .timer ? amber : nil)
        }
    }

    // Tocar no Otto à toa é chamar; tocar num timer é só abrir.
    private func link(_ now: Now) -> URL? { URL(string: now.state.scene == .home ? "otto://falar" : "otto://abrir") }
}

private struct Bicho: View {
    let state: NaIlha.ContentState
    let size: String
    var body: some View {
        Image("\(state.creature)-\(state.color)-\(size)").resizable().scaledToFit().accessibilityLabel("Otto")
    }
}

private struct Countdown: View {
    let state: NaIlha.ContentState
    var body: some View {
        Group {
            if let left = state.left {
                Text(left.clock).opacity(0.6)
            } else if let end = state.end {
                Text(timerInterval: min(state.start ?? .now, end) ... end, countsDown: true)
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(.trailing)
        .foregroundStyle(amber)
    }
}

private struct Ring: View {
    let state: NaIlha.ContentState
    var body: some View {
        if let end = state.end, state.left == nil {
            ProgressView(timerInterval: min(state.start ?? .now, end) ... end, countsDown: true) {} currentValueLabel: { Image(systemName: "timer").font(.system(size: 10, weight: .bold)) }
                .progressViewStyle(.circular)
                .tint(amber)
        } else {
            Image(systemName: "pause.fill").foregroundStyle(amber)
        }
    }
}

private struct Compact: View {
    let now: Now
    var body: some View {
        switch now.state.scene {
        case .home: Image(systemName: "waveform").font(.system(size: 14, weight: .semibold)).foregroundStyle(.white.opacity(0.7))
        case .reply: Text(now.state.title).font(.system(size: 13, weight: .semibold, design: .rounded)).lineLimit(1).frame(maxWidth: 60)
        case .timer:
            if now.isStale {
                Image(systemName: "bell.fill").foregroundStyle(amber)
            } else {
                Countdown(state: now.state).font(.system(size: 14, weight: .semibold, design: .rounded)).frame(width: (now.state.end?.timeIntervalSinceNow ?? now.state.left ?? 0) > 3600 ? 58 : 44)
            }
        }
    }
}

private struct Words: View {
    let now: Now
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 17, weight: .semibold, design: .rounded)).lineLimit(2)
            if !text.isEmpty { Text(text).font(.system(size: 14, design: .rounded)).foregroundStyle(.white.opacity(0.62)).lineLimit(2) }
        }
    }

    private var title: String {
        switch now.state.scene {
        case .home: "Fala que eu resolvo"
        case .reply: now.state.title
        case .timer: now.state.title.isEmpty ? (now.isStale ? "Acabou o tempo" : "Timer") : now.state.title
        }
    }

    private var text: String {
        guard now.state.scene == .timer else { return now.state.text }
        if now.isStale { return now.state.title.isEmpty ? "" : "Deu a hora." }
        if now.state.left != nil { return "Em pausa" }
        return now.state.end.map { "Até \($0.formatted(date: .omitted, time: .shortened))" } ?? ""
    }
}

private struct Buttons: View {
    let now: Now
    var body: some View {
        let (id, label) = (now.attributes.id, now.state.title)
        HStack(spacing: 8) {
            switch now.state.scene {
            case .home:
                Link(destination: URL(string: "otto://falar")!) { Pill(label: "Falar", icon: "waveform", strong: true) }
            case .reply:
                ForEach(now.state.buttons.prefix(2)) { one in Button(intent: ChoiceIntent(one.id)) { Pill(label: one.label, strong: one.strong) } }
            case .timer where now.isStale:
                Button(intent: TimerIntent("done", id, label)) { Pill(label: "Feito", icon: "checkmark", strong: true) }
                Button(intent: TimerIntent("again", id, label)) { Pill(label: "Em 10 min") }
            case .timer:
                if now.state.left == nil {
                    Button(intent: TimerIntent("pause", id, label)) { Pill(label: "Pausar", icon: "pause.fill") }
                } else {
                    Button(intent: TimerIntent("resume", id, label)) { Pill(label: "Continuar", icon: "play.fill", strong: true) }
                }
                Button(intent: TimerIntent("more", id, label)) { Pill(label: "Mais 1 min") }
                Button(intent: TimerIntent("cancel", id, label)) { Pill(label: "", icon: "xmark") }.accessibilityLabel("Cancelar")
            }
        }
        .buttonStyle(.plain)
    }
}

private struct Pill: View {
    var label: String
    var icon: String?
    var strong = false
    var body: some View {
        HStack(spacing: 6) {
            if let icon { Image(systemName: icon).font(.system(size: 13, weight: .bold)) }
            if !label.isEmpty { Text(label).lineLimit(1) }
        }
        .font(.system(size: 15, weight: .semibold, design: .rounded))
        .padding(.horizontal, label.isEmpty ? 0 : 16)
        .frame(width: label.isEmpty ? 40 : nil, height: 40)
        .frame(maxWidth: label.isEmpty ? nil : .infinity)
        .foregroundStyle(strong ? .black : .white)
        .background(strong ? AnyShapeStyle(.white) : AnyShapeStyle(.white.opacity(0.16)), in: .capsule)
    }
}

private struct LockScreen: View {
    let now: Now
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Bicho(state: now.state, size: "grande").frame(width: 74, height: 50)
                Words(now: now)
                Spacer(minLength: 0)
                if now.state.scene == .timer, !now.isStale { Countdown(state: now.state).font(.system(size: 32, weight: .semibold, design: .rounded)).frame(maxWidth: 120, alignment: .trailing) }
            }
            if now.state.scene != .home { Buttons(now: now) }
        }
        .foregroundStyle(.white)
        .padding(16)
    }
}
