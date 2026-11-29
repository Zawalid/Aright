import ArightCore
import ServiceManagement

/// Opening at login, through the system's own list.
@MainActor
final class SystemLoginItem: LoginItem {
    var state: LoginState {
        switch SMAppService.mainApp.status {
        case .enabled: .on
        case .requiresApproval: .needsApproval
        case .notRegistered: .off
        case .notFound: .off
        @unknown default: .unavailable
        }
    }

    func set(_ on: Bool) -> Bool {
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            return true
        } catch {
            return false
        }
    }
}
