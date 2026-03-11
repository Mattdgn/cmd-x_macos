cask "cmdx" do
  version "1.0"
  sha256 "REPLACE_WITH_SHA256"

  url "https://github.com/OWNER/cmdx/releases/download/v#{version}/CmdX.dmg"
  name "CmdX"
  desc "Cut & paste files in Finder with Cmd+X"
  homepage "https://github.com/OWNER/cmdx"

  app "CmdX.app"

  zap trash: [
    "~/Library/Preferences/com.cmdx.app.plist",
  ]
end
