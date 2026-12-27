cask "stamina" do
  version "{{VERSION}}"
  sha256 "{{SHA256}}"

  url "https://github.com/greatyingzi/stamina/releases/download/v#{version}/Stamina-#{version}.zip"
  name "Stamina"
  desc "Menu bar keep-awake app that lets the display sleep and lock"
  homepage "https://github.com/greatyingzi/stamina"

  livecheck do
    url :url
    strategy :github_latest
  end

  app "Stamina.app"

  caveats <<~EOS
    Stamina is ad-hoc signed rather than notarised, so macOS quarantines it and
    the first launch needs one approval:

      xattr -dr com.apple.quarantine /Applications/Stamina.app

    After the first launch, install the one-time lid helper from
    Settings → Behavior → Install lid helper… (administrator password), or run:

      sudo /Applications/Stamina.app/Contents/Resources/install-helper.sh

    Uninstall: use the commands in the project README; the lid helper lives at
    /Library/LaunchDaemons/com.greatyingzi.stamina.helper.plist and is root-owned.
  EOS

  zap trash: [
    "~/Library/Preferences/com.greatyingzi.stamina.plist",
    "~/Library/LaunchAgents/com.greatyingzi.stamina.login.plist",
    "~/Library/Application Support/Stamina",
  ]
end
