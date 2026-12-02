import ArightCore
import SwiftUI

/// What pressing Open would do as the desktop is now, and what came of the last press.
struct LayoutForecastSection: View {
    let forecast: LayoutForecast
    let report: LayoutReport?
    let icons: any IconProviding
    let appName: (String) -> String
    /// Nil when the last press cannot be taken back.
    var undo: (() -> Void)?

    var body: some View {
        SideSection(title: Branding.Copy.whenYouPressOpen) {
            VStack(alignment: .leading, spacing: 8) {
                if nothing {
                    note(Branding.Copy.nothingWouldHappen, Graphite.soft)
                }
                if !forecast.launches.isEmpty { apps(Branding.Copy.forecastOpens, forecast.launches) }
                if !forecast.places.isEmpty { apps(Branding.Copy.forecastMoves, forecast.places) }
                if !forecast.opens.isEmpty { words(Branding.Copy.forecastAlso, forecast.opens) }
                if !forecast.hides.isEmpty { apps(Branding.Copy.forecastHides, forecast.hides) }
                if !forecast.held.isEmpty { words(Branding.Copy.forecastWaits, forecast.held) }
                if !forecast.broken.isEmpty { words(Branding.Copy.forecastCannot, forecast.broken, Graphite.danger) }
                if let report { last(report) }
                if let undo { takeBack(undo) }
            }
            .padding(.horizontal, 14)
            .padding(.top, 4)
        }
    }

    private var nothing: Bool {
        forecast.launches.isEmpty && forecast.places.isEmpty && forecast.opens.isEmpty && forecast.held.isEmpty
            && forecast.broken.isEmpty
    }

    private func row(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(Graphite.soft)
                .frame(width: 56, height: 22, alignment: .leading)
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private func apps(_ title: String, _ bundleIDs: [String]) -> some View {
        row(title) {
            Wrapping {
                ForEach(bundleIDs, id: \.self) { bundleID in
                    AppIcon(bundleID: bundleID, icons: icons, side: 22)
                        .help(appName(bundleID))
                }
            }
        }
        .accessibilityLabel("\(title): \(bundleIDs.map(appName).joined(separator: ", "))")
    }

    private func words(_ title: String, _ items: [OpenItem], _ colour: Color = Graphite.text) -> some View {
        row(title) {
            note(items.map { Branding.Copy.itemName($0, appName: appName) }.joined(separator: ", "), colour)
                .padding(.top, 3)
        }
    }

    private func note(_ text: String, _ colour: Color) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(colour)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func takeBack(_ undo: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            note(Branding.Copy.undoOpenNote, Graphite.soft)
            Spacer(minLength: 0)
            Button(Branding.Copy.undoOpen, action: undo)
                .buttonStyle(QuietButtonStyle(height: 28))
                .fixedSize()
        }
    }

    private func last(_ report: LayoutReport) -> some View {
        let problem = Branding.Copy.layoutNote(report, appName: appName)
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: problem == nil ? "checkmark" : "exclamationmark.triangle")
                .font(.system(size: 11, weight: .bold))
                .accessibilityHidden(true)
            note(Branding.Copy.lastTime(problem, placed: report.map != nil), Graphite.text)
        }
        .foregroundStyle(problem == nil ? Graphite.soft : Graphite.markText)
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Graphite.desk))
    }
}
