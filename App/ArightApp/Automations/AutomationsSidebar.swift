import ArightCore
import SwiftUI

/// What can be done to an automation from its row.
struct AutomationListActions {
    var duplicate: (Automation.ID) -> Void = { _ in }
    /// Puts one where another is.
    var move: (Automation.ID, Automation.ID) -> Void = { _, _ in }
    /// Moves one up (-1) or down (1).
    var shift: (Automation.ID, Int) -> Void = { _, _ in }
    var delete: (Automation.ID) -> Void = { _ in }
    var export: (Automation.ID) -> Void = { _ in }
    var chooseFile: () -> Void = {}
}

/// The person's automations, under Automations in the sidebar, each with its switch.
struct AutomationsSidebar: View {
    let state: AutomationsScreen
    let icons: any IconProviding
    let select: (Automation.ID) -> Void
    let toggle: (Automation) -> Void
    let create: (Trigger) -> Void
    var actions = AutomationListActions()

    var body: some View {
        ForEach(state.automations) { automation in
            SidebarItem(title: automation.name, on: automation.id == state.editing?.id) {
                select(automation.id)
            } lead: {
                TriggerLead(trigger: automation.trigger, icons: icons, side: 20)
                    .frame(width: 28, height: 20)
            } tail: {
                Button {
                    toggle(automation)
                } label: {
                    OnOff(on: automation.isOn, small: true)
                }
                .buttonStyle(.plain)
                .disabled(automation.steps.isEmpty)
                .opacity(automation.steps.isEmpty ? 0.4 : 1)
                .help(automation.steps.isEmpty ? Branding.Copy.chooseStep : "")
                .accessibilityLabel(automation.name)
                .accessibilityAddTraits(automation.isOn ? .isSelected : [])
            }
            .modifier(Reorder(id: automation.id, drop: actions.move))
            .contextMenu { menu(automation) }
        }
        GlassMenu {
            ForEach(Array(state.starters.enumerated()), id: \.offset) { _, trigger in
                Button(Branding.Copy.starter(trigger).title) { create(trigger) }
            }
            SwiftUI.Divider()
            Button(Branding.Copy.fromAFile, action: actions.chooseFile)
        } label: {
            SidebarNew(title: Branding.Copy.newAutomation).frame(width: Graphite.navWidth - 32 - 12)
        }
    }

    @ViewBuilder
    private func menu(_ automation: Automation) -> some View {
        Button(automation.isOn ? Branding.Copy.switchOff : Branding.Copy.switchOn) { toggle(automation) }
            .disabled(automation.steps.isEmpty)
        Button(Branding.Copy.duplicate) { actions.duplicate(automation.id) }
        Button(Branding.Copy.exportAutomation) { actions.export(automation.id) }
        SwiftUI.Divider()
        Button(Branding.Copy.moveUp) { actions.shift(automation.id, -1) }
            .disabled(automation.id == state.automations.first?.id)
        Button(Branding.Copy.moveDown) { actions.shift(automation.id, 1) }
            .disabled(automation.id == state.automations.last?.id)
        SwiftUI.Divider()
        Button(Branding.Copy.delete) { actions.delete(automation.id) }
    }
}
