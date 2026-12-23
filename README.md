<p align="center"><img src="assets/icon.png" width="112" alt="Gachapon icon"></p>
<h1 align="center">Gachapon</h1>
<p align="center">Play Genshin Impact, Honkai: Star Rail, Zenless Zone Zero, Honkai Impact 3rd and Petit Planet on your Mac.<br>A native Liquid Glass launcher for Apple Silicon.</p>

[![English](https://img.shields.io/badge/English-0078D4?style=for-the-badge)](README.md)
[![Русский](https://img.shields.io/badge/%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-555555?style=for-the-badge)](readme/README.ru.md)
[![Українська](https://img.shields.io/badge/%D0%A3%D0%BA%D1%80%D0%B0%D1%97%D0%BD%D1%81%D1%8C%D0%BA%D0%B0-555555?style=for-the-badge)](readme/README.uk.md)
[![Deutsch](https://img.shields.io/badge/Deutsch-555555?style=for-the-badge)](readme/README.de.md)
[![Français](https://img.shields.io/badge/Fran%C3%A7ais-555555?style=for-the-badge)](readme/README.fr.md)
[![简体中文](https://img.shields.io/badge/%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-555555?style=for-the-badge)](readme/README.zh-CN.md)
[![日本語](https://img.shields.io/badge/%E6%97%A5%E6%9C%AC%E8%AA%9E-555555?style=for-the-badge)](readme/README.ja.md)
[![Tiếng Việt](https://img.shields.io/badge/Ti%E1%BA%BFng_Vi%E1%BB%87t-555555?style=for-the-badge)](readme/README.vi.md)

![Gachapon: Zenless Zone Zero page](assets/screenshots/launcher.jpg)

<table>
<tr><td><img src="assets/screenshots/home.jpg" alt="Home"></td><td><img src="assets/screenshots/play-settings.jpg" alt="Play Settings"></td></tr>
<tr><td><img src="assets/screenshots/game-settings.jpg" alt="Game settings"></td><td><img src="assets/screenshots/performance.jpg" alt="Help &amp; Performance"></td></tr>
<tr><td><img src="assets/screenshots/dependencies.jpg" alt="Dependencies"></td><td><img src="assets/screenshots/diagnostics.jpg" alt="Diagnostics"></td></tr>
</table>

## Features

- **Install and play in one place.** A short guide installs each game from HoYoverse's official servers; updates, repairs and voice packs follow.
- **Settings per game, tuned for you.** Click a game's poster to set its graphics (D3DMetal or DXMT), frame limit, in-game graphics, resolution and fullscreen. Optimize sets them all from how each game actually ran on your Mac.
- **See how games run.** Gachapon measures the frame rate of your sessions and charts them by graphics setup.
- **Libraries handled for you.** Wine, DXMT and D3DMetal install inside the app. One click updates them, and you can go back to an older version.
- **Wish, Warp and Signal history.** Pulls, pity and 5-stars per banner, read from the link the game saves.
- **Codes and check-in.** New redemption codes and daily check-in for each game, right on Home.
- **Crash help.** Diagnostics names what crashed and exports a bundle you can attach to a bug report.

## Install

1. Download `Gachapon-<version>.dmg` from [Releases](https://github.com/silent9669/Gachapon/releases/latest), open it and drag **Gachapon** to **Applications**.
2. Open the app. macOS says it can't verify the developer, because Gachapon isn't notarized by Apple. Click **Done**, open **System Settings → Privacy & Security** and click **Open Anyway**.
3. Still blocked? Run this in Terminal, then open the app again:

```bash
xattr -dr com.apple.quarantine /Applications/Gachapon.app
```

Or install with Homebrew, then continue at step 2:

```bash
brew tap silent9669/gachapon https://github.com/silent9669/Gachapon
brew trust silent9669/gachapon
brew install --cask gachapon
```

Needs an Apple Silicon Mac with macOS 27 or later. Rosetta 2 is offered on first launch if it's missing. Updates arrive through **Check for Updates…** in the app menu.

## Help

Found a bug or have an idea? [Open an issue](https://github.com/silent9669/Gachapon/issues). For install or launch problems, attach a diagnostics bundle: **Diagnostics** in the bottom bar → **Export Diagnostic Bundle…**. It removes paths and tokens.

## Is it safe?

Use at your own risk. To run under Wine, Gachapon uses community anti-cheat workarounds (jadeite, a Steam launcher shim) that may conflict with HoYoverse's Terms of Service, and a ban is possible. If you worry, try a new free-to-play account first. Features that change the game process, such as the Genshin Impact frame-rate unlock, are off by default and warn you before you turn them on. Gachapon downloads games only from HoYoverse's official servers, verifies every file and never asks for your password.

Gachapon is unofficial and not affiliated with HoYoverse (COGNOSPHERE) or Apple Inc. Game names and trademarks belong to their owners. Code and documentation here may be written with the help of AI agents. The software is provided as is, without warranty.

## Credits

[Wine](https://www.winehq.org) and CodeWeavers · [DXMT](https://github.com/3Shain/dxmt) by 3Shain · [jadeite](https://codeberg.org/mkrsym1/jadeite) by mkrsym1 · [genshin-fps-unlock](https://github.com/34736384/genshin-fps-unlock) by 34736384 (MIT), whose method the frame-rate unlock uses · [Collapse Launcher](https://github.com/CollapseLauncher/Collapse) (MIT), whose documented settings formats the in-game graphics use · Valve's Proton, source of the Steam shim · dbc-hbin for the Wine 11.20 + D3DMetal builds · an-anime-team and Michael Nelson for the Mainland China crash fix · Apple for D3DMetal and the Game Porting Toolkit, under Apple's terms, which the app asks you to accept.

## License

Free software under the [GNU General Public License v3.0](LICENSE) with one additional term under section 7(b), see [NOTICE](NOTICE). Components the app downloads at runtime, and the games, have their own licenses.
