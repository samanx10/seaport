# Template for samanx10/homebrew-tap. The release workflow fills in version
# and sha256 and pushes the result to the tap; don't publish this copy by hand.
cask "seaport" do
  version "0.0.0"
  sha256 "0000000000000000000000000000000000000000000000000000000000000000"

  url "https://github.com/samanx10/seaport/releases/download/v#{version}/SeaPort-#{version}.dmg",
      verified: "github.com/samanx10/seaport/"
  name "SeaPort"
  desc "Menu bar app that shows what's running on your localhost ports"
  homepage "https://seaport.samanp.xyz"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: ">= :sonoma"

  app "SeaPort.app"

  # Builds aren't notarized yet; without this, Gatekeeper blocks the first launch.
  postflight do
    system_command "/usr/bin/xattr",
                   args: ["-dr", "com.apple.quarantine", "#{appdir}/SeaPort.app"]
  end

  uninstall quit: "com.seaport.app"

  zap trash: [
    "~/Library/Caches/com.seaport.app",
    "~/Library/HTTPStorages/com.seaport.app",
    "~/Library/Preferences/com.seaport.app.plist",
  ]
end
