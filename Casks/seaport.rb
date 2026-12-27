cask "seaport" do
  version "1.0.0"
  sha256 "0000000000000000000000000000000000000000000000000000000000000000"

  url "https://github.com/samanx10/seaport/releases/download/v#{version}/SeaPort-#{version}.dmg",
      verified: "github.com/samanx10/seaport/"
  name "SeaPort"
  desc "Menu bar app for monitoring localhost ports"
  homepage "https://seaport.samanp.xyz"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: ">= :sonoma"

  app "SeaPort.app"

  zap trash: [
    "~/Library/Application Support/SeaPort",
    "~/Library/Caches/com.seaport.app",
    "~/Library/HTTPStorages/com.seaport.app",
    "~/Library/Preferences/com.seaport.app.plist",
    "~/Library/Saved Application State/com.seaport.app.savedState",
  ]
end
