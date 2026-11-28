import ArightCore
import SwiftUI

/// Where shapes are made and changed. The buttons do nothing until the behaviour is built.
struct ShapesPage: View {
    let state: ShapesScreen
    let icons: any IconProviding
    var appName: (String) -> String = { $0 }
    /// False when the shapes are listed in the sidebar.
    var showsStrip = true

    var body: some View {
        VStack(spacing: 0) {
            header.frame(height: Graphite.headerHeight)
            HStack(alignment: .top, spacing: 16) {
                // The tools stay against the picture, and the two sit in the middle of the room.
                VStack(spacing: 12) {
                    EditorCanvas(state: state, icons: icons, appName: appName)
                        .aspectRatio(state.screen.frame.width / max(state.screen.frame.height, 1), contentMode: .fit)
                        .overlay { if state.editor == nil { welcome } }
                        .overlay(alignment: .bottom) { note }
                    if state.editor != nil {
                        tools
                        Text(Branding.Copy.editorHint).font(.system(size: 12)).foregroundStyle(Graphite.soft)
                    }
                }
                .frame(maxHeight: .infinity)
                if let editor = state.editor {
                    SeatInspector(editor: editor, appName: appName)
                }
            }
            .padding(.horizontal, 16)
            if showsStrip {
                strip.padding(.horizontal, 16).padding(.vertical, 12)
            } else {
                Color.clear.frame(height: 16)
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
    }

    private var header: some View {
        ZStack {
            if let editor = state.editor {
                Text(editor.shape.name.isEmpty ? Branding.Copy.unnamedShape : editor.shape.name)
                    .font(.system(size: 13, weight: .semibold))
                HStack(spacing: 8) {
                    Spacer()
                    Button(Branding.Copy.useMyWindows) {}.buttonStyle(QuietButtonStyle())
                    Button(Branding.Copy.saveShape) {}.buttonStyle(AccentButtonStyle(height: 28))
                }
                .padding(.trailing, 12)
            } else {
                Text(Branding.Copy.pageShapes).font(.system(size: 13, weight: .semibold))
            }
        }
    }

    private var welcome: some View {
        VStack(spacing: 12) {
            Text(Branding.Copy.firstShapeTitle).font(.system(size: 17, weight: .semibold))
            Text(Branding.Copy.firstShapeBody)
                .foregroundStyle(Graphite.soft)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
            HStack(spacing: 8) {
                Button(Branding.Copy.newShape) {}.buttonStyle(AccentButtonStyle())
                Button(Branding.Copy.useMyWindows) {}.buttonStyle(QuietButtonStyle(height: 32))
                Button(Branding.Copy.drawOnScreen) {}.buttonStyle(QuietButtonStyle(height: 32))
            }
        }
    }

    @ViewBuilder
    private var note: some View {
        let refused = state.refusal.map(Branding.Copy.refusal)
        if let text = state.message ?? refused {
            Text(text)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .modifier(Raised(radius: 10))
                .padding(.bottom, 14)
        }
    }

    private var tools: some View {
        HStack(spacing: 4) {
            ForEach(EditorTool.allCases, id: \.self) { tool in
                let on = tool == state.tool
                HStack(spacing: 6) {
                    Image(systemName: tool.symbol)
                    Text(tool.title).font(.system(size: 12, weight: on ? .semibold : .regular))
                }
                .foregroundStyle(on ? Graphite.text : Graphite.soft)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(on ? Graphite.chosen : .clear))
            }
            Rectangle().fill(Graphite.rim).frame(width: 1, height: 16).padding(.horizontal, 6)
            Button {
            } label: {
                Image(systemName: "arrow.uturn.backward")
            }
            .buttonStyle(ToolButtonStyle())
            .disabled(state.editor?.canUndo != true)
            .accessibilityLabel(Branding.Copy.undo)
            Button {
            } label: {
                Image(systemName: "arrow.uturn.forward")
            }
            .buttonStyle(ToolButtonStyle())
            .disabled(state.editor?.canRedo != true)
            .accessibilityLabel(Branding.Copy.redo)
        }
    }

    private var strip: some View {
        HStack(alignment: .top, spacing: 6) {
            ForEach(state.shapes) { shape in
                let on = shape.id == state.editor?.shape.id
                VStack(spacing: 5) {
                    ShapeThumb(seats: shape.partition.seats, on: on, hovered: false)
                        .frame(width: 60, height: 42)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous).fill(on ? Graphite.chosen : .clear))
                    Text(shape.name).font(.system(size: 11)).foregroundStyle(on ? Graphite.text : Graphite.soft)
                }
                .lineLimit(1)
                .frame(width: 76)
            }
            VStack(spacing: 5) {
                Image(systemName: "plus")
                    .font(.system(size: 15))
                    .foregroundStyle(Graphite.soft)
                    .frame(width: 60, height: 42)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(Graphite.rim, style: StrokeStyle(lineWidth: 1, dash: [4, 4])))
                Text(Branding.Copy.newShape).font(.system(size: 11)).foregroundStyle(Graphite.soft)
            }
            .frame(width: 76)
            Spacer(minLength: 0)
        }
        .frame(height: Graphite.consoleHeight)
    }
}
