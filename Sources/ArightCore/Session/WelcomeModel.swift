import CoreGraphics
import Foundation
import Observation

/// Where the first run is. Apart from the permission, the steps are taken in this order.
public enum WelcomeStep: Int, CaseIterable, Sendable {
    case permission, press, again, putBack, keep
}

/// An arrangement the person tried during the first run, offered to be kept.
public struct TriedArrangement: Equatable, Sendable {
    public let entry: MapEntry
    public let screen: ScreenID
    /// The app in each seat; nil for an empty one.
    public let apps: [String?]

    public init(entry: MapEntry, screen: ScreenID, apps: [String?]) {
        self.entry = entry
        self.screen = screen
        self.apps = apps
    }
}

/// The first run: the permission, then a press, another, putting everything back, and keeping one.
@MainActor
@Observable
public final class WelcomeModel {
    public private(set) var step = WelcomeStep.permission
    /// Whether the first run should still come up by itself.
    public private(set) var isNeeded: Bool
    /// Whether it is under way, and so follows what is pressed.
    public private(set) var isRunning: Bool
    /// Why the last press did nothing.
    public private(set) var note: Outcome?
    /// The windows there were when the note was first shown against them.
    private var noted: Set<WindowID>?
    /// The arrangements tried, oldest first.
    public private(set) var tried: [TriedArrangement] = []
    /// Which of them would be kept.
    public private(set) var chosen = 0
    /// The name one was kept under.
    public private(set) var kept: String?
    public private(set) var keepFailed = false

    /// The page of the introduction on show; nil once it is behind.
    public private(set) var introPage: Int?
    /// How many pages the introduction has.
    public static let introPages = 5

    /// How far the run has come, apart from the permission.
    private var reached = WelcomeStep.press
    private var keeping = false
    private let store: any ChoiceStore
    private let system: any WindowSystem

    private static let offered = 4

    public init(store: any ChoiceStore, system: any WindowSystem) {
        self.store = store
        self.system = system
        isNeeded = !store.isWelcomed
        isRunning = !store.isWelcomed
        introPage = store.isWelcomed ? nil : 0
        look()
    }

    /// Notices the permission being given or taken away.
    public func look() {
        if !system.isTrusted {
            step = .permission
        } else if step == .permission {
            step = reached
        }
    }

    /// Whether this part of the run is behind.
    public func isFinished(_ part: WelcomeStep) -> Bool {
        part == .keep ? kept != nil : part.rawValue < reached.rawValue
    }

    public var isIntroducing: Bool { introPage != nil }

    public func nextIntro() {
        guard let page = introPage else { return }
        introPage = page + 1 < Self.introPages ? page + 1 : nil
    }

    /// Leaves out the introduction alone; the permission and the rest of the run still follow.
    public func skipIntro() {
        introPage = nil
    }

    public func backIntro() {
        guard let page = introPage else { return }
        introPage = max(page - 1, 0)
    }

    public func pressed(_ outcome: Outcome) {
        guard isRunning, !isIntroducing else { return }
        if outcome == .needsPermission { return look() }
        guard step != .permission else { return }
        noted = nil
        switch outcome {
        case .arranged(let map):
            note = nil
            record(map)
            if step == .press {
                end()
                advance(to: .again)
            } else if step == .again {
                advance(to: .putBack)
            }
        case .restored:
            note = nil
            if step == .putBack { advance(to: .keep) }
        case .nothingToArrange, .doesNotFit:
            note = outcome
        case .nothingToPutBack:
            if step == .putBack { note = outcome }
        case .needsPermission, .laidOut, .superseded:
            break
        }
    }

    /// The windows now in sight. Once they change, why the last press did nothing no longer holds.
    public func sees(_ windows: Set<WindowID>) {
        guard note != nil else { return }
        if noted == nil {
            noted = windows
        } else if noted != windows {
            note = nil
        }
    }

    public func choose(_ index: Int) {
        guard kept == nil, tried.indices.contains(index) else { return }
        chosen = index
    }

    /// Keeps the picked arrangement. `save` answers with the name it was saved under, or nil where it could not be.
    public func keep(name: String, or usual: String, save: (TriedArrangement, String) async -> String?) async {
        guard step == .keep, kept == nil, !keeping, tried.indices.contains(chosen) else { return }
        keeping = true
        defer { keeping = false }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        kept = await save(tried[chosen], trimmed.isEmpty ? usual : trimmed)
        keepFailed = kept == nil
    }

    /// Done with it, whether or not it was gone through.
    public func skip() {
        isRunning = false
        introPage = nil
        end()
    }

    /// Asked for again.
    public func again() {
        store.isWelcomed = false
        isNeeded = true
        isRunning = true
        reached = .press
        introPage = 0
        step = .permission
        note = nil
        tried = []
        chosen = 0
        kept = nil
        keepFailed = false
        look()
    }

    private func advance(to next: WelcomeStep) {
        reached = next
        step = next
    }

    private func record(_ map: ShapeMap) {
        guard map.entries.indices.contains(map.current), step != .keep else { return }
        let entry = map.entries[map.current]
        if let known = tried.firstIndex(where: { $0.entry.seats == entry.seats && $0.entry.windows == entry.windows }) {
            chosen = known
            return
        }
        let apps = Dictionary(zip(map.windows, map.apps), uniquingKeysWith: { first, _ in first })
        let seats = entry.seats.indices.map { seat in
            entry.windows.indices.contains(seat) ? apps[entry.windows[seat]] : nil
        }
        tried = Array((tried + [TriedArrangement(entry: entry, screen: map.screen, apps: seats)]).suffix(Self.offered))
        chosen = tried.count - 1
    }

    private func end() {
        isNeeded = false
        store.isWelcomed = true
    }
}
