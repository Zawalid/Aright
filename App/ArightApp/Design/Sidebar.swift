import AppKit
import SwiftUI

/// One line of a page's own list: a small picture, a name, and anything said or switched at its end.
struct SidebarItem<Lead: View, Tail: View>: View {
    let title: String
    var on = false
    let choose: () -> Void
    @ViewBuilder let lead: () -> Lead
    @ViewBuilder let tail: () -> Tail

    @State private var hovered = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        HStack(spacing: 6) {
            Button(action: choose) {
                HStack(spacing: 8) {
                    lead()
                    Text(title)
                        .font(.system(size: 12.5, weight: on ? .semibold : .regular))
                        .foregroundStyle(on ? Graphite.text : Graphite.text.opacity(0.82))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.touch(.give))
            .accessibilityAddTraits(on ? .isSelected : [])
            tail()
        }
        .padding(.horizontal, 8)
        .frame(height: 30)
        .background(shape.fill(on ? Graphite.chosen : (hovered ? Graphite.hover : .clear)))
        .animation(Motion.point, value: hovered)
        .animation(Motion.point, value: on)
        .onHover { hovered = $0 }
        .help(title)
    }
}

extension SidebarItem where Tail == EmptyView {
    init(
        title: String, on: Bool = false, choose: @escaping () -> Void, @ViewBuilder lead: @escaping () -> Lead
    ) {
        self.init(title: title, on: on, choose: choose, lead: lead, tail: { EmptyView() })
    }
}

/// The row that makes another one, at the foot of a page's list.
struct SidebarNew: View {
    let title: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus")
                .font(.system(size: 11, weight: .medium))
                .frame(width: 28, height: 20)
            Text(title).font(.system(size: 12.5))
            Spacer(minLength: 0)
        }
        .foregroundStyle(Graphite.soft)
        .padding(.horizontal, 8)
        .frame(height: 30)
        .contentShape(Rectangle())
    }
}

/// Drags the window from wherever it lies, which the strip at the top of the window needs since it holds no control.
struct WindowDragRegion: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ view: NSView, context: Context) {}

    private final class DragView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
    }
}
