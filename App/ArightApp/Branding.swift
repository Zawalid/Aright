/// Everything that names the app. The URL scheme is also declared in `project.yml`.
enum Branding {
    static let name = "Aright"
    static let menuBarSymbol = "rectangle.split.2x1"
    static let arrangeShortcut = "Control-Option-A"

    enum Copy {
        static let arrange = "Arrange"
        static let putBack = "Put Back"
        static let open = "Open Aright"
        static let quit = "Quit Aright"
        static let permissionTitle = "Let Aright move your windows"
        static let permissionBody =
            "macOS asks for the Accessibility permission before one app can move another app's windows. "
            + "Aright uses it for nothing else, and nothing leaves your Mac."
        static let openSettings = "Open Accessibility Settings"
        static let grantedTitle = "Ready"
        static let grantedBody = "Press \(Branding.arrangeShortcut) to arrange your windows."
        static let shortcutTaken = "A shortcut is already used by another app"
    }
}
