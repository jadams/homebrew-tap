cask "tailremote" do
  version "2.5.1"
  sha256 "872f186e9733a88fcfa41b5e506c01239c2e3f7a4322173bd8d2d197c25d3c17"

  url "https://github.com/LewisOrton/tailremote/releases/download/v#{version}/TailRemote-#{version}-arm64.dmg"
  name "TailRemote"
  desc "Peer-to-peer WebRTC remote desktop host over Tailscale and LAN"
  homepage "https://tailremote.com/"

  livecheck do
    url :url
    strategy :github_latest
  end

  auto_updates true
  depends_on arch: :arm64
  depends_on macos: :ventura

  app "TailRemote.app"
  binary "#{appdir}/TailRemote.app/Contents/MacOS/TailRemote", target: "tailremote"

  uninstall launchctl: "com.reddawn.tailremote.daemon",
            quit:      "com.reddawn.tailremote"

  zap trash: [
    "~/Library/Application Support/TailRemote",
    "~/Library/HTTPStorages/com.reddawn.tailremote",
    "~/Library/Preferences/com.reddawn.tailremote.plist",
  ]
end
