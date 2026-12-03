import ArightCore
import SwiftUI

/// What the person is pointing at or typing in the sidebar, which the model need not know.
struct SidebarUI: Equatable {
    var hovered: SidebarTarget?
    /// The section whose heading is pointed at.
    var heading: SidebarKind?
    /// The thing whose name is being typed, and what is typed so far.
    var renaming: SidebarTarget?
    var draft = ""
}

/// One of the person's things: its picture, name and keys, a way to run it while pointed at, and its menu.
struct SidebarRow<Lead: View, Items: View>: View {
    let title: String
    var on = false
    var keys: [String] = []
    var hovered = false
    /// The name field, while the name is being typed.
    var field: AnyView?
    /// What running it is called, and its symbol. Nil when it cannot be run.
    var runTitle: String?
    /// Nil for what has no switch. A switch that cannot be put on is idle.
    var isOn: Bool?
    var idle = false
    let choose: () -> Void
    var rename: () -> Void = {}
    var run: () -> Void = {}
    var toggle: () -> Void = {}
    @ViewBuilder let lead: () -> Lead
    @ViewBuilder let items: () -> Items

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        HStack(spacing: 4) {
            if let field {
                lead().frame(width: 28, height: 20).padding(.trailing, 4)
                field
            } else {
                name
                trailing
            }
            if let isOn {
                Button(action: toggle) { OnOff(on: isOn, small: true) }
                    .buttonStyle(.touch(.rise))
                    .disabled(idle)
                    .opacity(idle ? 0.4 : 1)
                    .help(idle ? Branding.Copy.chooseStep : (isOn ? Branding.Copy.switchOff : Branding.Copy.switchOn))
                    .accessibilityLabel(title)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                    .padding(.horizontal, 2)
            }
            if field == nil { more }
        }
        .padding(.leading, 8)
        .padding(.trailing, 5)
        .frame(height: 32)
        .background(shape.fill(on ? Graphite.chosen : (hovered ? Graphite.glow : .clear)))
        .animation(Motion.point, value: hovered)
        .animation(Motion.point, value: on)
        .contentShape(Rectangle())
        .contextMenu { items() }
    }

    private var name: some View {
        Button(action: choose) {
            HStack(spacing: 8) {
                lead().frame(width: 28, height: 20)
                Text(title)
                    .font(.system(size: 12.5, weight: on ? .semibold : .regular))
                    .foregroundStyle(on ? Graphite.text : Graphite.text.opacity(0.84))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.touch(.give))
        // On the name alone, so that two quick clicks of the switch beside it stay clicks.
        .simultaneousGesture(TapGesture(count: 2).onEnded(rename))
        .accessibilityAddTraits(on ? .isSelected : [])
        .help(title)
    }

    @ViewBuilder
    private var trailing: some View {
        if hovered, let runTitle {
            Button(action: run) {
                Image(systemName: "play.fill")
                    .font(.system(size: 9.5))
                    .foregroundStyle(Graphite.text)
                    .frame(width: 22, height: 22)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Graphite.chosen))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.touch(.wash(6)))
            .help(runTitle)
            .accessibilityLabel(runTitle)
        } else if !keys.isEmpty {
            Text(keys.joined())
                .font(.system(size: 11))
                .foregroundStyle(Graphite.soft)
                .lineLimit(1)
                .fixedSize()
        }
    }

    /// Always there, so that what can be done with a thing is never hidden behind a click with the other button. It
    /// stands last in every row, so that the menus make one column.
    private var more: some View {
        GlassMenu(feel: .wash(6), items: items) {
            Image(systemName: "ellipsis")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(hovered || on ? Graphite.text : Graphite.soft)
                .frame(width: 20, height: 22)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Branding.Copy.moreFor(title))
    }
}

/// Dragging a row and dropping another on it. Left out of pictures, which cannot draw it.
struct Reorder: ViewModifier {
    let id: UUID
    let drop: (UUID, UUID) -> Void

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
                .draggable(id.uuidString)
                .dropDestination(for: String.self) { dropped, _ in
                    guard let moved = dropped.first.flatMap(UUID.init(uuidString:)) else { return false }
                    drop(moved, id)
                    return true
                } isTargeted: {
                    targeted = $0
                }
        }
    }
}
