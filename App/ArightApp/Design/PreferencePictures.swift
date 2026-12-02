import ArightCore
import SwiftUI

/// How an app likes to sit, one picture each.
struct PreferencePictures: View {
    /// Nil when what is chosen differs.
    let selection: AppPreference?
    var options: [AppPreference] = [.tall, .small, .either]
    let choose: (AppPreference) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach(options, id: \.self) { preference in
                PlaceChoice(
                    title: preference.title, boxes: Self.boxes(preference), on: preference == selection
                ) { choose(preference) }
            }
        }
    }

    private static func boxes(_ preference: AppPreference) -> [(CGRect, Bool)] {
        let box = { (x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, mine: Bool) in
            (CGRect(x: x, y: y, width: w, height: h), mine)
        }
        return switch preference {
        case .tall: [box(0, 0, 0.52, 1, false), box(0.56, 0, 0.44, 1, true)]
        case .small: [box(0, 0, 0.64, 1, false), box(0.68, 0, 0.32, 0.43, true), box(0.68, 0.5, 0.32, 0.5, false)]
        case .either: [box(0, 0, 0.58, 1, false), box(0.62, 0, 0.38, 0.46, true), box(0.62, 0.54, 0.38, 0.46, true)]
        case .ignore: [box(0.06, 0.14, 0.54, 0.72, false), box(0.48, 0.02, 0.46, 0.62, false)]
        }
    }
}
