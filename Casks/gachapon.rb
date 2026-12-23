# SPDX-License-Identifier: GPL-3.0-only
# Gachapon — see LICENSE and NOTICE.
# release.yml rewrites version and sha256 after each release.
cask "gachapon" do
  version "1.4.0"
  sha256 "7bc746a0a0f1d5eaae6a66d9f559ee2e790de47d4dc39596351f84d52f4fa767"

  url "https://github.com/silent9669/Gachapon/releases/download/v#{version}/Gachapon-#{version}.dmg"
  name "Gachapon"
  desc "Launcher for HoYoverse games on Apple Silicon"
  homepage "https://github.com/silent9669/Gachapon"

  livecheck do
    url :url
    strategy :github_latest
  end

  auto_updates true
  depends_on arch: :arm64
  depends_on macos: :golden_gate

  app "Gachapon.app"

  zap trash: [
    "~/Library/Application Support/Gachapon",
    "~/Library/Caches/com.silent9669.gachapon",
    "~/Library/HTTPStorages/com.silent9669.gachapon",
    "~/Library/HTTPStorages/com.silent9669.gachapon.binarycookies",
    "~/Library/Preferences/com.silent9669.gachapon.plist",
  ]
end
