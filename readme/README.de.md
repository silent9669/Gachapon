<p align="center"><img src="../assets/icon.png" width="112" alt="Gachapon icon"></p>
<h1 align="center">Gachapon</h1>
<p align="center">Spiele Genshin Impact, Honkai: Star Rail und Zenless Zone Zero auf deinem Mac.<br>Ein nativer Liquid-Glass-Launcher für Apple Silicon.</p>

[![English](https://img.shields.io/badge/English-555555?style=for-the-badge)](../README.md)
[![Русский](https://img.shields.io/badge/%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-555555?style=for-the-badge)](README.ru.md)
[![Українська](https://img.shields.io/badge/%D0%A3%D0%BA%D1%80%D0%B0%D1%97%D0%BD%D1%81%D1%8C%D0%BA%D0%B0-555555?style=for-the-badge)](README.uk.md)
[![Deutsch](https://img.shields.io/badge/Deutsch-0078D4?style=for-the-badge)](README.de.md)
[![Français](https://img.shields.io/badge/Fran%C3%A7ais-555555?style=for-the-badge)](README.fr.md)
[![简体中文](https://img.shields.io/badge/%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-555555?style=for-the-badge)](README.zh-CN.md)
[![日本語](https://img.shields.io/badge/%E6%97%A5%E6%9C%AC%E8%AA%9E-555555?style=for-the-badge)](README.ja.md)
[![Tiếng Việt](https://img.shields.io/badge/Ti%E1%BA%BFng_Vi%E1%BB%87t-555555?style=for-the-badge)](README.vi.md)

![Gachapon: Zenless Zone Zero page with the glass navigation bar](../assets/screenshots/launcher.jpg)

![Home](../assets/screenshots/home.jpg)

![Play Settings](../assets/screenshots/play-settings.jpg)

![Dependencies](../assets/screenshots/dependencies.jpg)

![Diagnostics](../assets/screenshots/diagnostics.jpg)

## Funktionen

- **Liquid Glass, alles auf einem Bildschirm.** Eine schwebende Glasleiste unten wechselt zwischen Start, deinen Spielen und den Seiten der App. Bewege den Zeiger auf eine Taste, um ihren Namen zu sehen.
- **Start.** Ein Banner über die ganze Breite wechselt alle fünf Sekunden das Spiel; Spielen öffnet die Seite des Spiels. Darunter: heutige Spielzeit, Codes pro Spiel mit täglichem Check-in und deine Aktivität.
- **Codes.** Neue Codes für Genshin Impact, Honkai: Star Rail und Zenless Zone Zero kommen mit Datum von Prydwen. Ein Klick öffnet die offizielle Einlöseseite mit eingetragenem Code.
- **Eine Seite pro Spiel.** Artwork im ganzen Fenster, eine kompakte Spielen-Taste und ein ⋯-Menü für Einstellungen, Updates, Dateiprüfung, Sprachpakete, Bildschirmfotos, Wunsch-/Sprung-/Signalverlauf, HoYoLAB-Einträge und Protokolle. Petit Planet ist dabei.
- **Wunsch-, Sprung- und Signalverlauf.** Öffne den Verlauf einmal im Spiel, und Gachapon liest den gespeicherten Link und zeigt Züge, Pity und 5-Sterne pro Banner. Der Link wird nie protokolliert.
- **Discord-Status.** Zeigt in Discord, was du spielst. Aktiviere ihn in den Spieleinstellungen mit deiner Discord-Anwendungs-ID. Für Zenless Zone Zero öffnet der Signalverlauf auch HoYoLABs eigene Verlaufsseite; du meldest dich einmal an.
- **Geführte Installation.** Ort, Grafik und Startoptionen, Sprachpakete und eine Übersicht mit Größe und benötigten Abhängigkeiten.
- **Spieleinstellungen.** Game Mode, Controller, Sitzungsprotokolle und was dein Mac beim Spielen tut: wach bleiben, andere Apps und Gachapon ausblenden, einen Kurzbefehl ausführen. Die Kachel jedes Spiels öffnet seine eigenen Startoptionen (Grafik, Bildratenlimit, Retina, Overlay, Extras) und richtet ein, was noch fehlt.
- **Abhängigkeiten.** Eine Seite für Wine, DXMT, D3DMetal und die Extras, jeweils mit einer Zeile, wofür sie da sind: Versionen, Updates (inklusive MacGachas Wine 11.22), Fixieren und Aufräumen.
- **Themen.** Neun optionale Farbthemen, etwa Catppuccin, Tokyo Night und Dracula. Standardmäßig bleibt der Look nativ.
- **Controller.** Gachapon erkennt deinen Controller von selbst. L1/R1 wechseln die Seite, das Steuerkreuz bewegt die Markierung, Kreuz/A drückt sie und Kreis/B führt zurück zum Start.
- **Deine Daten bleiben lokal.** Spielzeit und Einstellungen verlassen deinen Mac nie. Sichere deine Einstellungen oder exportiere die Spielzeit als CSV.
- **Lastabschätzung.** Ein grüner, gelber oder roter Punkt neben jeder Einstellung zeigt, wie stark sie deinen Mac fordert.
- **Alles verwaltet.** Installation, Updates, Reparatur und Sprachpakete von den offiziellen HoYoverse-Servern, dazu Wine, DXMT und D3DMetal. Downloads lassen sich pausieren.
- **Hilfe & Leistung.** Probleme eines Spiels im Web suchen, bekannte Probleme lesen, einen Fehler melden und prüfen, was die Geschwindigkeit beeinflusst, etwa eine Bildwiederholrate, die nicht durch das Bildratenlimit teilbar ist, und `/etc/hosts`-Einträge, die das Spiel blockieren.
- **Diagnose.** Der letzte Absturz mit dem verursachenden Modul, Ereigniszähler, letzte Spielsitzungen und eine durchsuch- und filterbare Ereignisliste.
- **Quick Play in der Menüleiste.** Während du spielst, zeigt der Launcher Standbilder und nimmt dem Spiel keine GPU-Leistung weg.
- **Optionale Extras.** Metal-Leistungs-Overlay, Genshin-Framerate-Freischaltung und Surround-Sound. Standardmäßig alles aus.

## Installation

1. Lade `Gachapon-<Version>.dmg` von [Releases](https://github.com/silent9669/Gachapon/releases/latest) herunter, öffne die Datei und ziehe **Gachapon** in **Programme**.
2. Öffne die App. macOS meldet, dass der Entwickler nicht überprüft werden kann, weil Gachapon nicht von Apple notarisiert ist. Klicke auf **Fertig**, öffne **Systemeinstellungen → Datenschutz & Sicherheit** und klicke auf **Trotzdem öffnen**.
3. Wird sie weiter blockiert? Führe das im Terminal aus und öffne die App erneut:

```bash
xattr -dr com.apple.quarantine /Applications/Gachapon.app
```

Erfordert einen Mac mit Apple Silicon und macOS 27 oder neuer. Fehlt Rosetta 2, wird es beim ersten Start angeboten. Updates kommen über **Nach Updates suchen…** im App-Menü.

## Hilfe

Fehler gefunden oder eine Idee? [Eröffne ein Issue](https://github.com/silent9669/Gachapon/issues). Bei Problemen mit Installation oder Start hänge ein Diagnosepaket an: **Diagnose** in der Seitenleiste → **Diagnosepaket exportieren…**. Pfade und Tokens werden entfernt.

## Ist das sicher?

Nutzung auf eigene Gefahr. Damit die Spiele unter Wine starten, nutzt Gachapon Anti-Cheat-Workarounds der Community (jadeite, einen Steam-Launcher-Shim). Sie können gegen die Nutzungsbedingungen von HoYoverse verstoßen, eine Sperrung ist möglich. Wenn du Bedenken hast, probiere es zuerst mit einem neuen Free-to-play-Konto. Funktionen, die den Spielprozess verändern, etwa die Framerate-Freischaltung für Genshin Impact, sind standardmäßig aus und warnen dich vor dem Einschalten. Gachapon lädt Spiele nur von den offiziellen HoYoverse-Servern, prüft jede Datei und fragt nie nach deinem Passwort.

Gachapon ist inoffiziell und steht in keiner Verbindung zu HoYoverse (COGNOSPHERE) oder Apple Inc. Spielnamen und Marken gehören ihren Inhabern. Code und Dokumentation können mit Hilfe von KI-Agenten entstehen. Die Software wird ohne Gewähr bereitgestellt.

## Danksagung

[Wine](https://www.winehq.org) und CodeWeavers · [DXMT](https://github.com/3Shain/dxmt) von 3Shain · [jadeite](https://codeberg.org/mkrsym1/jadeite) von mkrsym1 · [genshin-fps-unlock](https://github.com/34736384/genshin-fps-unlock) von 34736384 (MIT), dessen Methode die Framerate-Freischaltung nutzt · Valves Proton, Quelle des Steam-Shims · dbc-hbin für die Wine-11.20-+-D3DMetal-Builds · an-anime-team und Michael Nelson für die Korrektur des Absturzes in Festlandchina · Apple für D3DMetal und das Game Porting Toolkit zu Apples Bedingungen, die die App dich akzeptieren lässt.

## Lizenz

Freie Software unter der [GNU General Public License v3.0](../LICENSE) mit einer zusätzlichen Bedingung nach Abschnitt 7(b), siehe [NOTICE](../NOTICE). Heruntergeladene Komponenten und die Spiele haben eigene Lizenzen.
