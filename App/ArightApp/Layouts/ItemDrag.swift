import ArightCore
import SwiftUI

/// A card being moved along the row travels as an address of its own, so that one kind of drop takes it and what
/// comes from outside.
private enum MovedItem {
    static let scheme = "aright-item"

    static func url(_ index: Int) -> URL { URL(string: "\(scheme):\(index)") ?? URL(fileURLWithPath: "/") }

    static func index(_ url: URL) -> Int? {
        url.scheme == scheme ? Int(url.absoluteString.dropFirst(scheme.count + 1)) : nil
    }
}

/// Takes files, folders and links dropped on the row. Left out of pictures, which cannot draw it.
struct DropsOn: ViewModifier {
    @Binding var targeted: Bool
    let drop: ([URL]) -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        if Graphite.offscreen {
            content
        } else {
            content
                .contentShape(Rectangle())
                .dropDestination(for: URL.self) { dropped, _ in
                    let outside = dropped.filter { MovedItem.index($0) == nil }
                    guard !outside.isEmpty else { return false }
                    drop(outside)
                    return true
                } isTargeted: {
                    targeted = $0
                }
        }
    }
}

/// A card that can be dragged to another's place.
struct MovableItem: ViewModifier {
    let index: Int
    let move: (Int, Int) -> Void
    let drop: ([URL]) -> Void

    @State private var targeted = false

    @ViewBuilder
    func body(content: Content) -> some View {
        if Graphite.offscreen {
            content
        } else {
            content
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(targeted ? Graphite.markLine : .clear)
                )
                .draggable(MovedItem.url(index))
                .dropDestination(for: URL.self) { dropped, _ in
                    guard let first = dropped.first else { return false }
                    if let moved = MovedItem.index(first) { move(moved, index) } else { drop(dropped) }
                    return true
                } isTargeted: {
                    targeted = $0
                }
        }
    }
}
