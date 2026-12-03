import Foundation

/// One automation as a file, with the layouts and shapes its steps use.
public struct SharedAutomation: Equatable, Sendable, Codable {
    fileprivate static let version = 1
    fileprivate static let kind = "aright-automation"

    public var automation: Automation
    public var layouts: [Layout]
    public var shapes: [UserShape]

    /// What its steps would run, to be shown before it is added.
    public var asking: [String] {
        var seen: Set<String> = []
        return automation.steps.compactMap(\.acting).filter { seen.insert($0).inserted }
    }

    private enum Key: String, CodingKey {
        case kind, version, automation, layouts, shapes
    }

    public init(automation: Automation, layouts: [Layout], shapes: [UserShape]) {
        self.automation = automation
        self.layouts = layouts
        self.shapes = shapes
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: Key.self)
        automation = try values.decode(Automation.self, forKey: .automation)
        layouts = try values.decode([Layout].self, forKey: .layouts)
        shapes = try values.decode([UserShape].self, forKey: .shapes)
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: Key.self)
        try values.encode(Self.kind, forKey: .kind)
        try values.encode(Self.version, forKey: .version)
        try values.encode(automation, forKey: .automation)
        try values.encode(layouts, forKey: .layouts)
        try values.encode(shapes, forKey: .shapes)
    }
}

/// Saves one automation to a file, and adds one from a file. What arrives is a new one, switched off, with no agreement
/// to run anything.
public struct AutomationSharing: Sendable {
    private let shapes: ShapeLibrary
    private let layouts: LayoutLibrary
    private let automations: AutomationLibrary

    public init(shapes: ShapeLibrary, layouts: LayoutLibrary, automations: AutomationLibrary) {
        self.shapes = shapes
        self.layouts = layouts
        self.automations = automations
    }

    public func export(_ id: UUID, to place: URL) -> Bool {
        guard let automation = automations.automations.first(where: { $0.id == id }) else { return false }
        let used = automation.steps.compactMap { step -> UUID? in
            switch step {
            case .layout(let wanted), .shape(let wanted): wanted
            case .open, .hideOthers, .link, .sound, .wait: nil
            }
        }
        let theirs = layouts.layouts.filter { used.contains($0.id) }.map(Self.unagreed)
        return SharedFile.write(
            SharedAutomation(
                automation: automation, layouts: theirs, shapes: shapes.shapes.filter { used.contains($0.id) }),
            to: place)
    }

    /// Reads a file without changing or running anything.
    public func read(_ place: URL) -> Result<SharedAutomation, BackupRefusal> {
        SharedFile.read(
            SharedAutomation.self, at: place, kind: SharedAutomation.kind, version: SharedAutomation.version
        ).flatMap { shared in
            guard shared.automation.isValid, shared.layouts.allSatisfy(\.isValid),
                shared.shapes.allSatisfy(\.isValid)
            else { return .failure(.unreadable) }
            guard
                SharedFile.showsAsItIs(
                    shapes: shared.shapes, layouts: shared.layouts, automations: [shared.automation])
            else { return .failure(.hidden) }
            return .success(shared)
        }
    }

    /// Adds it, with the layouts and shapes not already here. What `asking` lists comes only when `allowing`. Nil when
    /// it could not be saved.
    public func add(_ shared: SharedAutomation, allowing: Bool = false) -> UUID? {
        var copy = shared.automation
        copy.id = UUID()
        copy.isOn = false
        copy.name = unused(copy.name)
        if !allowing { copy.steps.removeAll { $0.acting != nil } }
        guard automations.save(copy) else { return nil }
        for layout in shared.layouts where !layouts.layouts.contains(where: { $0.id == layout.id }) {
            guard layouts.save(Self.unagreed(layout)) else { return nil }
        }
        for shape in shared.shapes where !shapes.shapes.contains(where: { $0.id == shape.id }) {
            guard shapes.save(shape) else { return nil }
        }
        return copy.id
    }

    private static func unagreed(_ layout: Layout) -> Layout {
        var copy = layout
        copy.approved = []
        return copy
    }

    private func unused(_ name: String) -> String {
        let used = Set(automations.automations.map(\.name))
        guard used.contains(name) else { return name }
        var number = 2
        while used.contains("\(name) \(number)") { number += 1 }
        return "\(name) \(number)"
    }
}
