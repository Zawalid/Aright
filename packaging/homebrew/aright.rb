# Homebrew cask for Aright. Lives in the tap repository Zawalid/homebrew-aright as Casks/aright.rb.
# `scripts/cask.sh <version>` prints this file with the version and the DMG's SHA-256 filled in.
cask "aright" do
  version "@VERSION@"
  sha256 "@SHA256@"

  url "https://github.com/Zawalid/Aright/releases/download/v#{version}/Aright-#{version}.dmg"
  name "Aright"
  desc "Arrange the open windows with one shortcut"
  homepage "https://aright.zawalid.com"

  depends_on macos: :sonoma

  app "Aright.app"

  zap trash: [
    "~/Library/Application Support/Aright",
    "~/Library/Caches/com.zawalid.aright",
    "~/Library/Preferences/com.zawalid.aright.plist",
  ]

  caveats <<~EOS
    Aright asks for Accessibility access the first time, to move other apps' windows.
    Allow it under System Settings, Privacy & Security, Accessibility.
  EOS
end
