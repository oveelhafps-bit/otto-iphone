import SwiftUI
import WebKit

struct Chip: View {
    let text: String
    var strong = false
    var body: some View {
        Text(text).font(.system(size: 15, weight: .semibold, design: .rounded)).padding(.horizontal, 16).frame(minHeight: 40)
            .foregroundStyle(strong ? .black : .white)
            .background(strong ? AnyShapeStyle(.white) : AnyShapeStyle(.white.opacity(0.16)), in: .capsule)
    }
}

/// Botões em linha, que passam para a de baixo quando não cabem.
struct Flow: Layout {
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

/// O veredito, no app e na folha de compartilhar.
struct GolpeView: View {
    let golpe: Golpe
    /// Abre o site na conversa de quem já caiu. Na folha de compartilhar não dá para abrir outro app.
    var help: (() -> Void)?
    var again: (() -> Void)?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                switch golpe.step {
                case .empty: EmptyView()
                case .reading: wait("Lendo o print")
                case .judging: wait("Conferindo")
                case let .trouble(say):
                    Text(say).font(.system(size: 20, weight: .semibold, design: .rounded))
                    if let again { Button(action: again) { Chip(text: "Tentar de novo", strong: true) } }
                case let .done(sentence): told(sentence)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
        .buttonStyle(.plain)
        .background { Behind(view: golpe.page.view).frame(width: 1, height: 1).opacity(0.01).accessibilityHidden(true) }
    }

    private func wait(_ text: String) -> some View {
        HStack(spacing: 12) {
            ProgressView().tint(.white)
            Text(text).font(.system(size: 22, weight: .semibold, design: .rounded))
        }
    }

    @ViewBuilder private func told(_ s: Sentence) -> some View {
        if let title = s.title { Text(title).font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(s.bad ? Color(red: 1, green: 0.42, blue: 0.38) : .white) }
        if let line = s.line { Text(line).font(.system(size: 18, design: .rounded)) }
        if !golpe.quote.isEmpty { Text("“\(golpe.quote.prefix(140))\(golpe.quote.count > 140 ? "…" : "")”").font(.system(size: 15, design: .rounded)).foregroundStyle(.white.opacity(0.6)) }
        if let question = s.question {
            Text(question.ask).font(.system(size: 20, weight: .semibold, design: .rounded)).padding(.top, 6)
            Flow { ForEach(question.choices, id: \.label) { one in Button { withAnimation(.snappy) { golpe.answer(one.then) } } label: { Chip(text: one.label, strong: true) } } }
        }
        ForEach(s.facts ?? [], id: \.label) { fact in
            HStack(alignment: .firstTextBaseline) {
                Text(fact.label).foregroundStyle(.white.opacity(0.6))
                Spacer()
                Text(fact.value).fontWeight(.semibold).multilineTextAlignment(.trailing)
            }
            .font(.system(size: 17, design: .rounded))
        }
        ForEach(s.reasons ?? [], id: \.title) { reason in
            VStack(alignment: .leading, spacing: 3) {
                Text(reason.title).font(.system(size: 17, weight: .semibold, design: .rounded))
                Text(reason.why).font(.system(size: 15, design: .rounded)).foregroundStyle(.white.opacity(0.7))
            }
        }
        ForEach(s.steps ?? [], id: \.self) { Text($0).font(.system(size: 17, design: .rounded)) }
        if let note = s.note { Text(note).font(.system(size: 15, design: .rounded)).foregroundStyle(.white.opacity(0.6)) }
        if s.bad {
            if let help { Button(action: help) { Chip(text: "Já cliquei ou paguei") } } else { Text("Já clicou ou pagou? Abra o Otto e diga “caí num golpe”.").font(.system(size: 15, design: .rounded)).foregroundStyle(.white.opacity(0.6)) }
        }
    }
}

/// Fora da tela o iPhone põe a página para dormir; com um ponto dela à vista, ela trabalha.
private struct Behind: UIViewRepresentable {
    let view: WKWebView
    func makeUIView(context _: Context) -> WKWebView { view }
    func updateUIView(_: WKWebView, context _: Context) {}
}
