import ArightCore
import SwiftUI

extension PreviewCatalog {
    /// The tour at each of its stops, over a page standing in for the one it shows.
    @MainActor
    static var tour: [PreviewScene] {
        TourStop.allCases.map { stop in
            let tour = TourModel()
            tour.start(at: stop)
            return PreviewScene(
                "tour-\(String(describing: stop))", width: MainWindowShell.size.width,
                height: MainWindowShell.size.height
            ) {
                PreviewPage(
                    page: stop.page, data: .sample, tour: tour,
                    content: {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(Graphite.card)
                            .padding(28)
                    })
            }
        }
    }
}
