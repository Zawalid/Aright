import ArightCore
import SwiftUI

/// The first window of the run: what Aright does, shown, and the permission it needs before it can. The rest of the
/// run happens over the person's own screen.
struct WelcomeView: View {
    var keys = Branding.standardKeys
    var openSettings: () -> Void = {}
    var skip: () -> Void = {}

    static let size = CGSize(width: 640, height: 524)

    var body: some View {
        VStack(spacing: 0) {
            PretendDesk(keys: keys)
                .frame(width: 440, height: 262)
                .padding(.bottom, 40)
            Text(Branding.Copy.welcomePermissionTitle)
                .font(.system(size: 22, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 8)
            Text(Branding.Copy.welcomePermissionBody)
                .foregroundStyle(Graphite.soft)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 18)
            Button(Branding.Copy.openSettings, action: openSettings)
                .buttonStyle(AccentButtonStyle(height: 36))
                .keyboardShortcut(.defaultAction)
                .padding(.bottom, 10)
            Text(Branding.Copy.welcomeWaiting).font(.system(size: 12)).foregroundStyle(Graphite.soft)
            Spacer(minLength: 0)
            HStack {
                Spacer()
                Button(Branding.Copy.skip, action: skip).buttonStyle(QuietButtonStyle(height: 28))
            }
        }
        .padding(.top, 46)
        .padding([.horizontal, .bottom], 20)
        .frame(width: Self.size.width, height: Self.size.height)
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
        .background(WindowGlass())
    }
}
