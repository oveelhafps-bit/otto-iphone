import SwiftUI
import WebKit

private let amber = Color(red: 1, green: 0.72, blue: 0.3)
private let bounce = Animation.spring(response: 0.42, dampingFraction: 0.74)

/// O fundo é a noite da cor dele; a ilha de verdade, lá em cima, cresce para conversar.
struct Tela: View {
    @Bindable var otto: Otto
    @State private var typed = ""
    @State private var sheet: Page?
    @FocusState private var typing: Bool
    enum Page: String, Identifiable { case things, settings; var id: String { rawValue } }

    var body: some View {
        ZStack(alignment: .top) {
            night.ignoresSafeArea()
            VStack(spacing: 14) {
                Spacer()
                Bicho(otto: otto).frame(height: 250).accessibilityHidden(true)
                Rectangle().fill(.white.opacity(0.14)).frame(height: 2).padding(.top, -14)
                timers
                ask
            }
            .padding(.bottom, 10)
            Ilha(otto: otto, chosen: { otto.ask($0) }).ignoresSafeArea(.container, edges: .top)
        }
        .onChange(of: otto.invite) { if otto.invite != nil { sheet = nil } }
        .alert("Ligar ao \(otto.invite?.name ?? "computador")?", isPresented: Binding { otto.invite != nil } set: { if !$0 { otto.invite = nil } }, presenting: otto.invite) { link in
            Button("Ligar") { otto.join(link) }
            Button("Cancelar", role: .cancel) {}
        } message: { _ in Text("Só ligue se este código está agora na tela do seu computador. O Otto de lá vai receber seus pedidos e seus gastos.") }
        .sheet(item: $sheet) { page in
            Group { if page == .things { Coisas(otto: otto) } else { Ajustes(otto: otto) } }.presentationDetents([.large]).presentationDragIndicator(.visible)
        }
        .task { if UserDefaults.standard.string(forKey: "folha") != nil { sheet = Page(rawValue: UserDefaults.standard.string(forKey: "folha")!) } }
    }

    private var night: some View {
        let body = Color(hex: otto.things.body)
        return LinearGradient(colors: [body.mix(with: .black, by: 0.86), body.mix(with: Color(white: 0.12), by: 0.62)], startPoint: .top, endPoint: .bottom)
            .animation(.easeInOut(duration: 0.6), value: otto.things.body)
    }

    private var timers: some View {
        VStack(spacing: 8) {
            ForEach(otto.things.timers.prefix(3)) { timer in TimerRow(timer: timer, otto: otto) }
        }
        .padding(.horizontal, 16)
        .animation(bounce, value: otto.things.timers.map(\.id))
    }

    private var ask: some View {
        HStack(spacing: 10) {
            round("list.bullet", "Minhas coisas") { sheet = .things }
            TextField("Escreva um pedido", text: $typed)
                .focused($typing)
                .submitLabel(.send)
                .onSubmit { let text = typed.trimmingCharacters(in: .whitespaces); typed = ""; if !text.isEmpty { otto.ask(text) } }
                .padding(.horizontal, 18)
                .frame(height: 52)
                .background(.black.opacity(0.35), in: .capsule)
            Button { typing = false; otto.listen() } label: {
                Image(systemName: otto.mood == .hearing ? "checkmark" : "mic.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.black)
                    .frame(width: 60, height: 60)
                    .background(.white, in: .circle)
                    .scaleEffect(1 + otto.level * 0.14)
                    .animation(.easeOut(duration: 0.12), value: otto.level)
            }
            .accessibilityLabel(otto.mood == .hearing ? "Terminei de falar" : "Falar")
            round("gearshape.fill", "Ajustes") { sheet = .settings }
        }
        .padding(.horizontal, 14)
    }

    private func round(_ icon: String, _ name: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) { Image(systemName: icon).font(.system(size: 17, weight: .semibold)).foregroundStyle(.white.opacity(0.85)).frame(width: 44, height: 52) }.accessibilityLabel(name)
    }
}

/// Encosta na ilha de verdade e desce com o que ele ouviu e respondeu.
private struct Ilha: View {
    let otto: Otto
    let chosen: (String) -> Void
    private static let ideas = ["Timer de 10 minutos", "Gastei 20 reais no almoço", "Vai chover hoje?"]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if otto.mood == .hearing {
                Text(otto.heard.isEmpty ? "Pode falar" : otto.heard).font(.system(size: 22, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(otto.heard.isEmpty ? 0.6 : 1))
                Wave(level: otto.level)
            } else if otto.mood == .thinking {
                Text(otto.heard).font(.system(size: 15, design: .rounded)).foregroundStyle(.white.opacity(0.6)).lineLimit(2)
                Text(otto.slow ? "Está demorando, mas sigo tentando" : "Pensando").font(.system(size: 22, weight: .semibold, design: .rounded))
                if otto.slow { Button { otto.stop() } label: { Chip(text: "Parar") } }
            } else if let reply = otto.reply {
                if !otto.heard.isEmpty { Text(otto.heard).font(.system(size: 15, design: .rounded)).foregroundStyle(.white.opacity(0.6)).lineLimit(2) }
                ViewThatFits(in: .vertical) {
                    words(reply)
                    ScrollView { words(reply) }
                }
                .frame(maxHeight: 300)
                if !reply.buttons.isEmpty { choices(reply.buttons) }
                if reply.code == "no-key" { Text("Os ajustes ficam na engrenagem, aqui embaixo.").font(.system(size: 14, design: .rounded)).foregroundStyle(.white.opacity(0.6)) }
            } else {
                Text("Fala que eu resolvo").font(.system(size: 22, weight: .semibold, design: .rounded))
                Flow {
                    ForEach(Self.ideas, id: \.self) { idea in Button { chosen(idea) } label: { Chip(text: idea) } }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: 52, leading: 24, bottom: 22, trailing: 24))
        .background(.black, in: .rect(cornerRadius: 44, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .animation(bounce, value: otto.mood)
        .animation(bounce, value: otto.heard)
        .animation(bounce, value: otto.slow)
        .animation(bounce, value: otto.reply?.say)
    }

    private func words(_ reply: Reply) -> some View {
        Text(reply.say).font(.system(size: reply.say.count > 140 ? 17 : 22, weight: .semibold, design: .rounded)).frame(maxWidth: .infinity, alignment: .leading).textSelection(.enabled)
    }

    private func choices(_ buttons: [NaIlha.Choice]) -> some View {
        Flow { ForEach(buttons) { one in Button { Task { await otto.choose(one.id) } } label: { Chip(text: one.label, strong: one.strong) } } }
    }
}

private struct Chip: View {
    let text: String
    var strong = false
    var body: some View {
        Text(text).font(.system(size: 15, weight: .semibold, design: .rounded)).padding(.horizontal, 16).frame(height: 40)
            .foregroundStyle(strong ? .black : .white)
            .background(strong ? AnyShapeStyle(.white) : AnyShapeStyle(.white.opacity(0.16)), in: .capsule)
    }
}

private struct Wave: View {
    let level: Double
    var body: some View {
        TimelineView(.animation) { now in
            HStack(spacing: 4) {
                ForEach(0 ..< 22, id: \.self) { i in
                    let sway = 0.5 + 0.5 * sin(now.date.timeIntervalSinceReferenceDate * 7 + Double(i) * 0.9)
                    Capsule().fill(.white).frame(width: 4, height: 5 + 26 * level * sway)
                }
            }
            .frame(height: 32)
        }
        .accessibilityHidden(true)
    }
}

/// Botões em linha, que passam para a de baixo quando não cabem.
private struct Flow: Layout {
    var gap: CGFloat = 8
    private func places(_ width: CGFloat, _ views: Subviews) -> ([CGPoint], CGSize) {
        var (x, y, row, wide): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        let points = views.map { view in
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { (x, y, row) = (0, y + row + gap, 0) }
            defer { x += size.width + gap; row = max(row, size.height); wide = max(wide, x - gap) }
            return CGPoint(x: x, y: y)
        }
        return (points, CGSize(width: wide, height: y + row))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize { places(proposal.width ?? .infinity, subviews).1 }
    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        for (view, at) in zip(subviews, places(bounds.width, subviews).0) { view.place(at: CGPoint(x: bounds.minX + at.x, y: bounds.minY + at.y), proposal: .unspecified) }
    }
}

private struct TimerRow: View {
    let timer: Things.Clock
    let otto: Otto
    var body: some View {
        HStack(spacing: 4) {
            Group {
                if let left = timer.left { Text((left / 1000).clock).opacity(0.6) } else if let end = timer.end { Text(timerInterval: min(.now, end) ... end, countsDown: true) }
            }
            .font(.system(size: 24, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(amber)
            Text(Avisos.name(timer.label)).font(.system(size: 16, design: .rounded)).lineLimit(1).padding(.leading, 8)
            Spacer()
            touch(timer.left == nil ? "pause.fill" : "play.fill", timer.left == nil ? "Pausar" : "Continuar", timer.left == nil ? "pause" : "resume")
            touch("plus", "Mais 1 minuto", "more")
            touch("xmark", "Cancelar", "cancel")
        }
        .padding(.leading, 18).padding(.trailing, 6)
        .frame(height: 54)
        .background(.black.opacity(0.35), in: .capsule)
    }

    private func touch(_ icon: String, _ name: String, _ action: String) -> some View {
        Button { Task { await otto.act(action, timer.id, timer.label ?? "") } } label: { Image(systemName: icon).font(.system(size: 15, weight: .bold)).foregroundStyle(.white).frame(width: 44, height: 44) }.accessibilityLabel(name)
    }
}

/// O bicho vivo, com o mesmo código do PC (veja bicho/vivo.js).
private struct Bicho: UIViewRepresentable {
    let otto: Otto

    final class Page: NSObject, WKNavigationDelegate {
        var ready = false
        var look = ""
        func webView(_ view: WKWebView, didFinish _: WKNavigation!) {
            ready = true
            view.evaluateJavaScript(look)
        }

        // Quando falta memória o iPhone derruba a página, e ele sumiria.
        func webViewWebContentProcessDidTerminate(_ view: WKWebView) {
            ready = false
            Bicho.load(view)
        }
    }

    func makeCoordinator() -> Page { Page() }
    func makeUIView(context: Context) -> WKWebView {
        let view = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        (view.isOpaque, view.backgroundColor, view.scrollView.backgroundColor, view.scrollView.isScrollEnabled) = (false, .clear, .clear, false)
        view.navigationDelegate = context.coordinator
        Self.load(view)
        otto.pet = { [weak view] name in view?.evaluateJavaScript("otto.feel('\(name)')") }
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        let mood = switch otto.mood { case .rest: "calmo"; case .hearing: "atento"; case .thinking: "pensando" }
        let kind = otto.things.creature.map { "'\($0)'" } ?? "null"
        let look = "otto.become(\(kind), '\(otto.things.body)'); otto.mood('\(mood)')"
        let page = context.coordinator
        if page.look != look {
            page.look = look
            if page.ready { view.evaluateJavaScript(look) }
        }
        if page.ready, otto.level > 0.35 { view.evaluateJavaScript("otto.hear(\(otto.level))") }
    }

    static func load(_ view: WKWebView) {
        guard let url = Bundle.main.url(forResource: "bicho", withExtension: "html") else { return }
        view.loadFileURL(url, allowingReadAccessTo: url)
    }
}

extension Color {
    init(hex: String) {
        let n = UInt32(hex.dropFirst(), radix: 16) ?? 0
        self.init(red: Double(n >> 16 & 255) / 255, green: Double(n >> 8 & 255) / 255, blue: Double(n & 255) / 255)
    }
}
