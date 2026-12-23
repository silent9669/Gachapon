<p align="center"><img src="../assets/icon.png" width="112" alt="Gachapon icon"></p>
<h1 align="center">Gachapon</h1>
<p align="center">Mac で『原神』『崩壊：スターレイル』『ゼンレスゾーンゼロ』『崩壊3rd』『Petit Planet』を遊ぼう。<br>Apple Silicon 向けのネイティブな Liquid Glass ランチャー。</p>

[![English](https://img.shields.io/badge/English-555555?style=for-the-badge)](../README.md)
[![Русский](https://img.shields.io/badge/%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-555555?style=for-the-badge)](README.ru.md)
[![Українська](https://img.shields.io/badge/%D0%A3%D0%BA%D1%80%D0%B0%D1%97%D0%BD%D1%81%D1%8C%D0%BA%D0%B0-555555?style=for-the-badge)](README.uk.md)
[![Deutsch](https://img.shields.io/badge/Deutsch-555555?style=for-the-badge)](README.de.md)
[![Français](https://img.shields.io/badge/Fran%C3%A7ais-555555?style=for-the-badge)](README.fr.md)
[![简体中文](https://img.shields.io/badge/%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-555555?style=for-the-badge)](README.zh-CN.md)
[![日本語](https://img.shields.io/badge/%E6%97%A5%E6%9C%AC%E8%AA%9E-0078D4?style=for-the-badge)](README.ja.md)
[![Tiếng Việt](https://img.shields.io/badge/Ti%E1%BA%BFng_Vi%E1%BB%87t-555555?style=for-the-badge)](README.vi.md)

![Gachapon：ゼンレスゾーンゼロのページ](../assets/screenshots/launcher.jpg)

<table>
<tr><td><img src="../assets/screenshots/home.jpg" alt="ホーム"></td><td><img src="../assets/screenshots/play-settings.jpg" alt="プレイ設定"></td></tr>
<tr><td><img src="../assets/screenshots/game-settings.jpg" alt="ゲームごとの設定"></td><td><img src="../assets/screenshots/performance.jpg" alt="ヘルプとパフォーマンス"></td></tr>
<tr><td><img src="../assets/screenshots/dependencies.jpg" alt="依存関係"></td><td><img src="../assets/screenshots/diagnostics.jpg" alt="診断"></td></tr>
</table>

## 機能

- **インストールもプレイもここで。**短いガイドで各ゲームを HoYoverse 公式サーバーからインストール。アップデート、修復、ボイスパックも続けて行えます。
- **ゲームごとの設定を自動で最適化。**ゲームのポスターをクリックして、グラフィックス（D3DMetal または DXMT）、フレームレート上限、ゲーム内グラフィック、解像度、フルスクリーンを設定。「最適化」は各ゲームが実際にどう動いたかをもとにすべてを設定します。
- **ゲームの動作が見える。**プレイごとのフレームレートを計測し、グラフィックス構成別にグラフで表示します。
- **ライブラリはおまかせ。**Wine、DXMT、D3DMetal はアプリ内でインストール。ワンクリックで更新でき、以前のバージョンにも戻せます。
- **祈願・跳躍・信号の記録。**ゲームが保存したリンクから、バナーごとの回数・天井・★5 を表示します。
- **コードとログインボーナス。**新しい引き換えコードと各ゲームのデイリーログインをホームで。
- **クラッシュの手がかり。**診断で何が落ちたかを確認し、バグ報告に添付できるバンドルを書き出せます。

## インストール

1. [Releases](https://github.com/silent9669/Gachapon/releases/latest) から `Gachapon-<バージョン>.dmg` をダウンロードして開き、**Gachapon** を**アプリケーション**にドラッグします。
2. アプリを開きます。Gachapon は Apple の公証を受けていないため、macOS は開発元を確認できないと表示します。**完了**をクリックし、**システム設定 → プライバシーとセキュリティ**を開いて**このまま開く**をクリックします。
3. それでもブロックされる場合は、ターミナルで次を実行してからアプリを開き直してください：

```bash
xattr -dr com.apple.quarantine /Applications/Gachapon.app
```

Homebrew でもインストールできます。その後は手順 2 から進めてください：

```bash
brew tap silent9669/gachapon https://github.com/silent9669/Gachapon
brew trust silent9669/gachapon
brew install --cask gachapon
```

Apple Silicon の Mac と macOS 27 以降が必要です。Rosetta 2 がない場合は初回起動時にインストールを案内します。アップデートはアプリメニューの**アップデートを確認…**から届きます。

## ヘルプ

不具合やアイデアがあれば [issue を作成](https://github.com/silent9669/Gachapon/issues)してください。インストールや起動の問題では、診断バンドルを添付してください：下部バーの**診断** → **診断バンドルを書き出す…**。パスとトークンは取り除かれます。

## 安全ですか？

自己責任でご利用ください。Wine で動かすため、Gachapon はコミュニティのアンチチートの回避策（jadeite、Steam ランチャーのシム）を使います。これらは HoYoverse の利用規約に反する可能性があり、アカウント停止の恐れがあります。不安な場合は、まず新しい基本無料のアカウントで試してください。『原神』のフレームレート解除のようにゲームのプロセスを変更する機能は初期設定でオフで、オンにする前に警告します。Gachapon は HoYoverse の公式サーバーからのみゲームをダウンロードし、すべてのファイルを検証し、パスワードを求めることはありません。

Gachapon は非公式のプロジェクトで、HoYoverse（COGNOSPHERE）および Apple Inc. とは関係ありません。ゲーム名と商標は各所有者に帰属します。ここにあるコードとドキュメントは AI エージェントの支援で作成されている場合があります。本ソフトウェアは現状のまま、保証なしで提供されます。

## 謝辞

[Wine](https://www.winehq.org) と CodeWeavers · 3Shain の [DXMT](https://github.com/3Shain/dxmt) · mkrsym1 の [jadeite](https://codeberg.org/mkrsym1/jadeite) · 34736384 の [genshin-fps-unlock](https://github.com/34736384/genshin-fps-unlock)（MIT）：フレームレート解除はその手法を使っています · [Collapse Launcher](https://github.com/CollapseLauncher/Collapse)（MIT）。ゲーム内グラフィックはその公開された設定形式を使っています · Steam シムの元になった Valve の Proton · Wine 11.20 + D3DMetal ビルドを提供した dbc-hbin · 中国本土でのクラッシュ修正の an-anime-team と Michael Nelson · D3DMetal と Game Porting Toolkit の Apple（Apple の条件が適用され、アプリが同意を求めます）。

## ライセンス

[GNU General Public License v3.0](../LICENSE) の自由ソフトウェアで、第 7(b) 条の追加条件があります（[NOTICE](../NOTICE) を参照）。アプリがダウンロードするコンポーネントとゲームには、それぞれのライセンスがあります。
