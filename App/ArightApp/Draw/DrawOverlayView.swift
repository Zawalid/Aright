import ArightCore
import SwiftUI

/// Where the drawing has got to.
enum DrawStep: Equatable {
    case drawing, naming, saved, givingUp
}

struct DrawActions {
    var name: () -> Void = {}
    var save: () -> Void = {}
    var cancel: () -> Void = {}
    var keep: () -> Void = {}
    var close: () -> Void = {}
    var arrange: () -> Void = {}
}

/// Drawing at full size, over the screen itself.
struct DrawOverlayView: View {
    let state: ShapesScreen
    var step = DrawStep.drawing
    let icons: any IconProviding
    var actions = ShapesActions()
    var draw = DrawActions()

    @State private var ui = EditorUI()
    @FocusState private var naming: Bool

    var body: some View {
        // The bar sits at the top, clear of the tools that open along the bottom of a box.
        ZStack(alignment: .top) {
            Color.black.opacity(0.62)
            if let editor = state.editor {
                SeatBoard(
                    editor: editor, apps: state.apps, icons: icons, appName: appName, actions: actions, ui: $ui
                )
                .opacity(0.92)
                // Over the dimmed screen the boxes are always the dark ones.
                .environment(\.colorScheme, .dark)
                .padding(8)
                .allowsHitTesting(step == .drawing)
            }
            VStack(spacing: 10) {
                if let text = state.message.map(Branding.Copy.message) ?? state.refusal.map(Branding.Copy.refusal) {
                    Text(text).padding(.horizontal, 14).padding(.vertical, 9).modifier(Raised(radius: 10))
                }
                bar.padding(8).modifier(Raised(radius: 14))
            }
            .padding(.top, 28)
        }
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
    }

    private func appName(_ bundleID: String) -> String {
        state.apps.first { $0.bundleID == bundleID }?.name ?? Branding.Copy.appName(bundleID)
    }

    @ViewBuilder
    private var bar: some View {
        HStack(spacing: 12) {
            switch step {
            case .drawing:
                Text(Branding.Copy.drawHint).foregroundStyle(Graphite.soft).padding(.leading, 8)
                Button {
                    actions.edit { editor in
                        editor.undo()
                        return nil
                    }
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .buttonStyle(ToolButtonStyle())
                .keyboardShortcut("z", modifiers: .command)
                .disabled(state.editor?.canUndo != true)
                .accessibilityLabel(Branding.Copy.undo)
                Button(Branding.Copy.cancelKey, action: draw.cancel).buttonStyle(QuietButtonStyle(height: 32))
                Button(Branding.Copy.saveKey, action: draw.name)
                    .buttonStyle(AccentButtonStyle())
                    .keyboardShortcut(.defaultAction)
            case .naming:
                TextField(
                    Branding.Copy.shapeName,
                    text: Binding(get: { state.editor?.shape.name ?? "" }, set: actions.rename)
                )
                .textFieldStyle(.roundedBorder)
                .frame(width: 240)
                .focused($naming)
                .onAppear { naming = true }
                .onSubmit(draw.save)
                Button(Branding.Copy.cancelKey, action: draw.keep).buttonStyle(QuietButtonStyle(height: 32))
                Button(Branding.Copy.saveShape, action: draw.save).buttonStyle(AccentButtonStyle())
            case .saved:
                Text(Branding.Copy.savedShape(state.editor?.shape.name ?? "")).padding(.leading, 8)
                Button(Branding.Copy.done, action: draw.close).buttonStyle(QuietButtonStyle(height: 32))
                // No Return key here: the one that saved must not go on to move windows.
                Button(Branding.Copy.arrangeWithIt, action: draw.arrange)
                    .buttonStyle(AccentButtonStyle())
            case .givingUp:
                Text(Branding.Copy.giveUpDrawing).padding(.leading, 8)
                Button(Branding.Copy.keepEditing, action: draw.keep).buttonStyle(QuietButtonStyle(height: 32))
                Button(Branding.Copy.discard, action: draw.close).buttonStyle(AccentButtonStyle())
            }
        }
    }
}
