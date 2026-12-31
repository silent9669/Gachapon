# SPDX-License-Identifier: GPL-3.0-only
# Gachapon — see LICENSE and NOTICE.
# release.yml rewrites version and sha256 after each release.
cask "gachapon" do
  version "1.8.3"
  sha256 "70995cf089e1bb4e3dfc7f8c9cd66384a5b474fd9be55d0ed37155961b2fb184"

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
