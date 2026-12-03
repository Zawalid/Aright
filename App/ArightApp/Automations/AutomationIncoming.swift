import ArightCore
import SwiftUI

/// What a file holds, over the page, until the person adds it or not.
struct IncomingAutomation: View {
    let shared: SharedAutomation
    let state: AutomationsScreen
    let actions: AutomationsActions

    /// More steps than this are only counted.
    private static let shown = 6

    var body: some View {
        ZStack {
            Color.black.opacity(0.4).contentShape(Rectangle()).onTapGesture {}
            card
                .frame(width: 400)
                .modifier(Raised(radius: 14))
                .padding(24)
        }
    }

    /// The names in the file stand beside those already here.
    private var words: AutomationWords {
        var known = state
        known.layouts += shared.layouts
        known.shapes += shared.shapes
        return AutomationWords(state: known)
    }

    private var card: some View {
        let words = self.words
        let automation = shared.automation
        let asking = shared.asking
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(Branding.Copy.addFromFile(automation.name)).font(.system(size: 16, weight: .semibold))
                Text(words.start(automation)).foregroundStyle(Graphite.soft)
            }
            VStack(alignment: .leading, spacing: 7) {
                ForEach(Array(automation.steps.prefix(Self.shown).enumerated()), id: \.offset) { _, step in
                    let (title, detail) = words.step(step)
                    HStack(spacing: 10) {
                        IconTile(symbol: step.symbol, side: 24)
                        Text(title)
                        Text(detail).foregroundStyle(Graphite.soft).lineLimit(1).truncationMode(.middle)
                    }
                }
                if automation.steps.count > Self.shown {
                    Text(Branding.Copy.andMore(automation.steps.count - Self.shown)).foregroundStyle(Graphite.soft)
                }
            }
            if !asking.isEmpty {
                Text(Branding.Copy.fileRuns).font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
                commands(asking)
            }
            Text(Branding.Copy.arrivesOff)
                .font(.system(size: 12))
                .foregroundStyle(Graphite.soft)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button(Branding.Copy.cancel, action: actions.cancelIncoming)
                    .buttonStyle(QuietButtonStyle(height: 28))
                Spacer(minLength: 0)
                if asking.isEmpty {
                    Button(Branding.Copy.addIt) { actions.addIncoming(false) }
                        .buttonStyle(AccentButtonStyle(height: 28))
                } else {
                    Button(Branding.Copy.addWith) { actions.addIncoming(true) }
                        .buttonStyle(QuietButtonStyle(height: 28))
                    Button(Branding.Copy.addWithout) { actions.addIncoming(false) }
                        .buttonStyle(AccentButtonStyle(height: 28))
                }
            }
        }
        .padding(18)
    }

    /// Every command in full, however many there are: nothing is agreed to unseen.
    @ViewBuilder
    private func commands(_ asking: [String]) -> some View {
        let list = VStack(spacing: 4) {
            ForEach(asking, id: \.self) { command in
                Text(command)
                    .font(.system(size: 11.5, design: .monospaced))
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Graphite.hover))
            }
        }
        if Graphite.offscreen {
            list
        } else {
            ViewThatFits(in: .vertical) {
                list
                ScrollView { list }
            }
            .frame(maxHeight: 180)
        }
    }
}
