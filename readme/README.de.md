<p align="center"><img src="../assets/icon.png" width="112" alt="Gachapon icon"></p>
<h1 align="center">Gachapon</h1>
<p align="center">Spiele Genshin Impact, Honkai: Star Rail, Zenless Zone Zero, Honkai Impact 3rd und Petit Planet auf deinem Mac.<br>Ein nativer Liquid-Glass-Launcher für Apple Silicon.</p>

[![English](https://img.shields.io/badge/English-555555?style=for-the-badge)](../README.md)
[![Русский](https://img.shields.io/badge/%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-555555?style=for-the-badge)](README.ru.md)
[![Українська](https://img.shields.io/badge/%D0%A3%D0%BA%D1%80%D0%B0%D1%97%D0%BD%D1%81%D1%8C%D0%BA%D0%B0-555555?style=for-the-badge)](README.uk.md)
[![Deutsch](https://img.shields.io/badge/Deutsch-0078D4?style=for-the-badge)](README.de.md)
[![Français](https://img.shields.io/badge/Fran%C3%A7ais-555555?style=for-the-badge)](README.fr.md)
[![简体中文](https://img.shields.io/badge/%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-555555?style=for-the-badge)](README.zh-CN.md)
[![日本語](https://img.shields.io/badge/%E6%97%A5%E6%9C%AC%E8%AA%9E-555555?style=for-the-badge)](README.ja.md)
[![Tiếng Việt](https://img.shields.io/badge/Ti%E1%BA%BFng_Vi%E1%BB%87t-555555?style=for-the-badge)](README.vi.md)

![Gachapon: Seite von Zenless Zone Zero](../assets/screenshots/launcher.jpg)

<table>
<tr><td><img src="../assets/screenshots/home.jpg" alt="Start"></td><td><img src="../assets/screenshots/play-settings.jpg" alt="Spieleinstellungen"></td></tr>
<tr><td><img src="../assets/screenshots/game-settings.jpg" alt="Einstellungen eines Spiels"></td><td><img src="../assets/screenshots/performance.jpg" alt="Hilfe &amp; Leistung"></td></tr>
<tr><td><img src="../assets/screenshots/dependencies.jpg" alt="Abhängigkeiten"></td><td><img src="../assets/screenshots/diagnostics.jpg" alt="Diagnose"></td></tr>
</table>

## Funktionen

- **Installieren und spielen an einem Ort.** Eine kurze Anleitung installiert jedes Spiel von den offiziellen HoYoverse-Servern; Updates, Reparaturen und Sprachpakete folgen.
- **Einstellungen pro Spiel, für dich abgestimmt.** Klicke auf das Poster eines Spiels und stelle Grafik (D3DMetal oder DXMT), Bildratenlimit, Grafik im Spiel, Auflösung und Vollbild ein. „Optimieren“ stellt alles danach ein, wie jedes Spiel auf deinem Mac tatsächlich lief.
- **Sehen, wie Spiele laufen.** Gachapon misst die Bildrate deiner Sitzungen und zeigt sie als Diagramm nach Grafikvariante.
- **Bibliotheken werden verwaltet.** Wine, DXMT und D3DMetal installierst du direkt in der App. Ein Klick aktualisiert sie, und du kannst zu einer älteren Version zurück.
- **Wunsch-, Sprung- und Signalverlauf.** Züge, Pity und 5-Sterne pro Banner, gelesen aus dem Link, den das Spiel speichert.
- **Codes und Check-in.** Neue Einlösecodes und der tägliche Check-in für jedes Spiel direkt auf der Startseite.
- **Hilfe bei Abstürzen.** Die Diagnose zeigt, was abgestürzt ist, und exportiert ein Paket für Fehlerberichte.

## Installation

1. Lade `Gachapon-<Version>.dmg` von [Releases](https://github.com/silent9669/Gachapon/releases/latest) herunter, öffne die Datei und ziehe **Gachapon** in **Programme**.
2. Öffne die App. macOS meldet, dass der Entwickler nicht überprüft werden kann, weil Gachapon nicht von Apple notarisiert ist. Klicke auf **Fertig**, öffne **Systemeinstellungen → Datenschutz & Sicherheit** und klicke auf **Trotzdem öffnen**.
3. Wird sie weiter blockiert? Führe das im Terminal aus und öffne die App erneut:

```bash
xattr -dr com.apple.quarantine /Applications/Gachapon.app
```

Oder mit Homebrew installieren und bei Schritt 2 weitermachen:

```bash
brew tap silent9669/gachapon https://github.com/silent9669/Gachapon
brew trust silent9669/gachapon
brew install --cask gachapon
```

Erfordert einen Mac mit Apple Silicon und macOS 27 oder neuer. Fehlt Rosetta 2, wird es beim ersten Start angeboten. Updates kommen über **Nach Updates suchen…** im App-Menü.

## Hilfe

Fehler gefunden oder eine Idee? [Eröffne ein Issue](https://github.com/silent9669/Gachapon/issues). Bei Problemen mit Installation oder Start hänge ein Diagnosepaket an: **Diagnose** in der unteren Leiste → **Diagnosepaket exportieren…**. Pfade und Tokens werden entfernt.

## Ist das sicher?

Nutzung auf eigene Gefahr. Damit die Spiele unter Wine starten, nutzt Gachapon Anti-Cheat-Workarounds der Community (jadeite, einen Steam-Launcher-Shim). Sie können gegen die Nutzungsbedingungen von HoYoverse verstoßen, eine Sperrung ist möglich. Wenn du Bedenken hast, probiere es zuerst mit einem neuen Free-to-play-Konto. Funktionen, die den Spielprozess verändern, etwa die Framerate-Freischaltung für Genshin Impact, sind standardmäßig aus und warnen dich vor dem Einschalten. Gachapon lädt Spiele nur von den offiziellen HoYoverse-Servern, prüft jede Datei und fragt nie nach deinem Passwort.

Gachapon ist inoffiziell und steht in keiner Verbindung zu HoYoverse (COGNOSPHERE) oder Apple Inc. Spielnamen und Marken gehören ihren Inhabern. Code und Dokumentation können mit Hilfe von KI-Agenten entstehen. Die Software wird ohne Gewähr bereitgestellt.

## Danksagung

[Wine](https://www.winehq.org) und CodeWeavers · [DXMT](https://github.com/3Shain/dxmt) von 3Shain · [jadeite](https://codeberg.org/mkrsym1/jadeite) von mkrsym1 · [genshin-fps-unlock](https://github.com/34736384/genshin-fps-unlock) von 34736384 (MIT), dessen Methode die Framerate-Freischaltung nutzt · [Collapse Launcher](https://github.com/CollapseLauncher/Collapse) (MIT), dessen dokumentierte Einstellungsformate die Grafik im Spiel nutzt · Valves Proton, Quelle des Steam-Shims · dbc-hbin für die Wine-11.20-+-D3DMetal-Builds · an-anime-team und Michael Nelson für die Korrektur des Absturzes in Festlandchina · Apple für D3DMetal und das Game Porting Toolkit zu Apples Bedingungen, die die App dich akzeptieren lässt.

## Lizenz

Freie Software unter der [GNU General Public License v3.0](../LICENSE) mit einer zusätzlichen Bedingung nach Abschnitt 7(b), siehe [NOTICE](../NOTICE). Heruntergeladene Komponenten und die Spiele haben eigene Lizenzen.
