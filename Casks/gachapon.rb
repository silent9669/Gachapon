# SPDX-License-Identifier: GPL-3.0-only
# Gachapon — see LICENSE and NOTICE.
# release.yml rewrites version and sha256 after each release.
cask "gachapon" do
  version "1.8.0"
  sha256 "65665e997d54b55e27e98e08e430b6fc6257d4e7facbe7e85b086f70b649981d"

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
