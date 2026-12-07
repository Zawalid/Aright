import CoreGraphics

/// The chapters of the introduction, in order.
enum IntroChapter: Int, CaseIterable {
    case mess, press, layouts, automations, ready
}

/// Where everything in the introduction is, at each moment of each chapter. All of it is in the coordinates of the
/// picture, which is `size` however large the screen is.
enum IntroScript {
    static let size = CGSize(width: 1440, height: 900)

    /// A window's place, and whether it is out at all.
    struct Place: Equatable {
        var frame: CGRect
        var shown = true
        /// Higher lies on top.
        var depth: Double = 0
    }

    private static let wide = CGRect(x: 190, y: 226, width: 1060, height: 512)
    private static let narrowed = CGRect(x: 96, y: 226, width: 808, height: 512)

    /// The screen drawn in the picture.
    static func desk(_ chapter: IntroChapter, beat: Int) -> CGRect {
        chapter == .automations && connected(beat) ? narrowed : wide
    }

    /// The screen that gets connected.
    static let display = CGRect(x: 936, y: 318, width: 420, height: 300)

    static func connected(_ beat: Int) -> Bool { beat % 2 == 1 }

    /// The names of the layouts shown, and which one a moment shows.
    static let layoutNames = ["Writing", "Building", "Calls"]

    static func layout(_ beat: Int) -> Int { beat % layoutNames.count }

    /// The part of a drawn screen that windows may use.
    private static func usable(_ desk: CGRect) -> CGRect {
        CGRect(x: desk.minX + 9, y: desk.minY + 31, width: desk.width - 18, height: desk.height - 40)
    }

    private static func inside(_ area: CGRect, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat)
        -> CGRect
    {
        CGRect(
            x: area.minX + x * area.width, y: area.minY + y * area.height, width: width * area.width,
            height: height * area.height
        ).insetBy(dx: 3, dy: 3)
    }

    private typealias Shares = [MockApp: (CGFloat, CGFloat, CGFloat, CGFloat)]

    /// Windows left where they fell, the later ones over the earlier.
    private static let heap: Shares = [
        .calendar: (0.45, 0.42, 0.36, 0.54), .editor: (0.07, 0.08, 0.50, 0.70), .music: (0.74, 0.05, 0.21, 0.58),
        .notes: (0.12, 0.40, 0.30, 0.56), .browser: (0.30, 0.03, 0.47, 0.68), .chat: (0.60, 0.28, 0.27, 0.66),
    ]

    /// The order the heap piles up in.
    static let piling: [MockApp] = [.calendar, .editor, .music, .notes, .browser, .chat]

    private static let arrangements: [Shares] = [
        [
            .editor: (0, 0, 0.42, 1), .browser: (0.42, 0, 0.36, 0.6), .music: (0.78, 0, 0.22, 0.6),
            .chat: (0.42, 0.6, 0.19, 0.4), .notes: (0.61, 0.6, 0.19, 0.4), .calendar: (0.8, 0.6, 0.2, 0.4),
        ],
        [
            .editor: (0, 0, 1.0 / 3, 0.5), .browser: (1.0 / 3, 0, 1.0 / 3, 0.5), .chat: (2.0 / 3, 0, 1.0 / 3, 0.5),
            .notes: (0, 0.5, 1.0 / 3, 0.5), .calendar: (1.0 / 3, 0.5, 1.0 / 3, 0.5),
            .music: (2.0 / 3, 0.5, 1.0 / 3, 0.5),
        ],
        [
            .editor: (0.24, 0, 0.52, 1), .browser: (0, 0, 0.24, 0.34), .chat: (0, 0.34, 0.24, 0.33),
            .notes: (0, 0.67, 0.24, 0.33), .calendar: (0.76, 0, 0.24, 0.5), .music: (0.76, 0.5, 0.24, 0.5),
        ],
    ]

    private static let setups: [Shares] = [
        [.notes: (0, 0, 0.56, 1), .browser: (0.56, 0, 0.44, 1)],
        [.editor: (0, 0, 0.56, 1), .browser: (0.56, 0, 0.44, 0.6), .music: (0.56, 0.6, 0.44, 0.4)],
        [.chat: (0, 0, 0.62, 1), .calendar: (0.62, 0, 0.38, 0.58), .notes: (0.62, 0.58, 0.38, 0.42)],
    ]

    /// Where a window is. In the first chapter a beat is one more window landing on the heap; in the second, nought is
    /// the heap and each beat after is a press.
    static func place(_ app: MockApp, in chapter: IntroChapter, beat: Int) -> Place {
        let area = usable(desk(chapter, beat: beat))
        let out = { (shares: Shares, depth: Double) -> Place in
            guard let share = shares[app] else {
                // Not part of this setup: it waits, small, at the foot of the screen.
                return Place(
                    frame: CGRect(x: area.midX - 60, y: area.maxY - 60, width: 120, height: 60), shown: false)
            }
            return Place(frame: inside(area, share.0, share.1, share.2, share.3), depth: depth)
        }
        let order = Double(piling.firstIndex(of: app) ?? 0)
        switch chapter {
        case .mess:
            var place = out(heap, order)
            if Int(order) >= beat {
                place.shown = false
                place.frame = place.frame.offsetBy(dx: 0, dy: -26)
            }
            return place
        case .press:
            return beat == 0 ? out(heap, order) : out(arrangements[(beat - 1) % arrangements.count], order)
        case .layouts:
            return out(setups[layout(beat)], order)
        case .automations:
            guard connected(beat) else { return out(arrangements[0], order) }
            let onMain: Shares = [
                .editor: (0, 0, 0.56, 1), .browser: (0.56, 0, 0.44, 0.6), .music: (0.56, 0.6, 0.44, 0.4),
            ]
            if onMain[app] != nil { return out(onMain, order) }
            let second: Shares = [
                .chat: (0, 0, 0.5, 1), .calendar: (0.5, 0, 0.5, 0.55), .notes: (0.5, 0.55, 0.5, 0.45),
            ]
            let screen = display.insetBy(dx: 7, dy: 7)
            let share = second[app] ?? (0, 0, 1, 1)
            return Place(frame: inside(screen, share.0, share.1, share.2, share.3), depth: order)
        case .ready:
            return out(arrangements[0], order)
        }
    }
}
