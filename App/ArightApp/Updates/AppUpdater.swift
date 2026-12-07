import ArightCore
import Foundation
import Observation

#if !PREVIEW_RENDER
    import Sparkle
#endif

/// In app updates through Sparkle. The feed is attached to the latest release; every update is checked against the key
/// in the app before anything is installed, and what is new is always shown first. Sparkle asks once whether to look by
/// itself. Without a real key the updater is never started, so such a build makes no connection at all.
///
/// An update found while the app is in the background has its window behind others, so the menu bar panel says so too.
///
/// The preview tool draws screens without Sparkle, and gets an updater that is never there.
@MainActor
@Observable
final class AppUpdater: NSObject {
    private(set) var isAvailable = false
    /// The version found by itself and not looked at yet.
    private(set) var waiting: String?
    private var automatic = false

    var checksAutomatically: Bool {
        get { automatic }
        set {
            automatic = newValue
            apply(newValue)
        }
    }

    #if PREVIEW_RENDER
        func start() {}
        func checkNow() {}
        private func apply(_ automatically: Bool) {}
    #else
        @ObservationIgnored private var controller: SPUStandardUpdaterController?
        @ObservationIgnored private var watching: NSKeyValueObservation?

        /// Called once the app has finished launching. Not at all in the self test.
        func start() {
            let key = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String
            guard controller == nil, UpdateKey.isReal(key) else { return }
            #if DEBUG
                // A debug build must not offer to replace itself with the published app.
                guard ProcessInfo.processInfo.environment["ARIGHT_FEED_URL"] != nil else { return }
            #endif
            let controller = SPUStandardUpdaterController(
                startingUpdater: true, updaterDelegate: self, userDriverDelegate: self)
            self.controller = controller
            isAvailable = true
            // The answer to Sparkle's own question changes this too, and the switch has to follow.
            watching = controller.updater.observe(\.automaticallyChecksForUpdates, options: [.initial, .new]) {
                [weak self] _, change in
                guard let value = change.newValue else { return }
                Task { @MainActor in self?.automatic = value }
            }
        }

        func checkNow() {
            controller?.checkForUpdates(nil)
        }

        private func apply(_ automatically: Bool) {
            controller?.updater.automaticallyChecksForUpdates = automatically
        }
    #endif
}

#if !PREVIEW_RENDER
    extension AppUpdater: SPUUpdaterDelegate {
        #if DEBUG
            /// Debug builds only: a local feed, to try an update without publishing one.
            nonisolated func feedURLString(for updater: SPUUpdater) -> String? {
                ProcessInfo.processInfo.environment["ARIGHT_FEED_URL"]
            }
        #endif
    }

    // Sparkle calls these on the main thread.
    extension AppUpdater: @preconcurrency SPUStandardUserDriverDelegate {
        var supportsGentleScheduledUpdateReminders: Bool { true }

        func standardUserDriverWillHandleShowingUpdate(
            _ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState
        ) {
            if !state.userInitiated { waiting = update.displayVersionString }
        }

        func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) {
            waiting = nil
        }

        func standardUserDriverWillFinishUpdateSession() {
            waiting = nil
        }
    }
#endif
