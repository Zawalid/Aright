import ArightCore
import SwiftUI

/// The person's automations, under Automations in the sidebar, each with its switch.
struct AutomationsSidebar: View {
    let state: AutomationsScreen
    let icons: any IconProviding
    let select: (Automation.ID) -> Void
    let toggle: (Automation) -> Void
    let create: (Trigger) -> Void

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
        }
        GlassMenu {
            ForEach(Array(state.starters.enumerated()), id: \.offset) { _, trigger in
                Button(Branding.Copy.starter(trigger).title) { create(trigger) }
            }
        } label: {
            SidebarNew(title: Branding.Copy.newAutomation).frame(width: Graphite.navWidth - 32 - 12)
        }
    }
}
