import AppKit
import ArightCore
import SwiftUI

/// The window cut in two: the sidebar, which can be widened or put away, and what is beside it.
struct ShellFrame<Side: View, Content: View>: View {
    let sidebar: SidebarModel
    @ViewBuilder let side: () -> Side
    @ViewBuilder let content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduced

    /// Where the button stands once the sidebar is away: just past the window buttons.
    private static var pastButtons: CGFloat { 80 }

    var body: some View {
        ZStack(alignment: .topLeading) {
            HStack(spacing: 0) {
                // It stays in place while put away, cut to no width, so that it can slide out and back.
                side()
                    .frame(width: sidebar.width)
                    .frame(width: sidebar.isHidden ? 0 : sidebar.width, alignment: .trailing)
                    .clipped()
                    .opacity(sidebar.isHidden ? 0 : 1)
                    .allowsHitTesting(!sidebar.isHidden)
                    .disabled(sidebar.isHidden)
                    .accessibilityHidden(sidebar.isHidden)
                    .overlay(alignment: .trailing) {
                        if !sidebar.isHidden { ResizeHandle(sidebar: sidebar).offset(x: 3) }
                    }
                    .zIndex(1)
                content().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if !Graphite.offscreen { WindowDragRegion().frame(height: Graphite.titleBand) }
            toggle
                .padding(.leading, sidebar.isHidden ? Self.pastButtons : sidebar.width - 34)
                .padding(.top, 4)
        }
        // Only on putting away and bringing back: dragging the edge follows the pointer exactly.
        .animation(Motion.glide(reduced), value: sidebar.isHidden)
    }

    private var toggle: some View {
        let title = sidebar.isHidden ? Branding.Copy.showSidebar : Branding.Copy.hideSidebar
        return Button {
            sidebar.isHidden.toggle()
        } label: {
            Image(systemName: "sidebar.left")
                .font(.system(size: 12.5))
                .foregroundStyle(Graphite.soft)
                .frame(width: 26, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.touch(.wash(7)))
        .help(title)
        .accessibilityLabel(title)
    }
}

/// The edge of the sidebar, dragged to widen it.
private struct ResizeHandle: View {
    let sidebar: SidebarModel

    @State private var start: CGFloat?
    @State private var pointed = false

    var body: some View {
        Color.clear
            .frame(width: 7)
            .contentShape(Rectangle())
            .onHover(perform: point)
            // Put away from the keys while pointed at, it would otherwise leave its cursor behind.
            .onDisappear { point(false) }
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: .global)
                    .onChanged { drag in
                        let from = start ?? sidebar.width
                        start = from
                        sidebar.setWidth(from + drag.translation.width)
                    }
                    .onEnded { _ in start = nil }
            )
            .accessibilityHidden(true)
    }

    private func point(_ inside: Bool) {
        guard inside != pointed else { return }
        pointed = inside
        if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
    }
}

/// A list that belongs to a page, between the sidebar and the rest of it.
struct PageList<Content: View>: View {
    @ViewBuilder let content: () -> Content

    static var width: CGFloat { 196 }

    var body: some View {
        Scrolling {
            VStack(alignment: .leading, spacing: 1) { content() }
                .padding(.horizontal, 10)
                .padding(.top, Graphite.titleBand + 12)
                .padding(.bottom, 12)
                .frame(width: Self.width)
        }
        .frame(width: Self.width)
        .frame(maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .trailing) { Rectangle().fill(Graphite.line).frame(width: 1) }
    }
}
