<p align="center"><img src="../assets/icon.png" width="112" alt="Gachapon icon"></p>
<h1 align="center">Gachapon</h1>
<p align="center">Mac で『原神』『崩壊：スターレイル』『ゼンレスゾーンゼロ』を遊ぼう。<br>Apple Silicon 向けのネイティブな Liquid Glass ランチャー。</p>

[![English](https://img.shields.io/badge/English-555555?style=for-the-badge)](../README.md)
[![Русский](https://img.shields.io/badge/%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-555555?style=for-the-badge)](README.ru.md)
[![Українська](https://img.shields.io/badge/%D0%A3%D0%BA%D1%80%D0%B0%D1%97%D0%BD%D1%81%D1%8C%D0%BA%D0%B0-555555?style=for-the-badge)](README.uk.md)
[![Deutsch](https://img.shields.io/badge/Deutsch-555555?style=for-the-badge)](README.de.md)
[![Français](https://img.shields.io/badge/Fran%C3%A7ais-555555?style=for-the-badge)](README.fr.md)
[![简体中文](https://img.shields.io/badge/%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-555555?style=for-the-badge)](README.zh-CN.md)
[![日本語](https://img.shields.io/badge/%E6%97%A5%E6%9C%AC%E8%AA%9E-0078D4?style=for-the-badge)](README.ja.md)
[![Tiếng Việt](https://img.shields.io/badge/Ti%E1%BA%BFng_Vi%E1%BB%87t-555555?style=for-the-badge)](README.vi.md)

![Gachapon: Zenless Zone Zero page with the glass navigation bar](../assets/screenshots/launcher.jpg)

![Home](../assets/screenshots/home.jpg)

![Play Settings](../assets/screenshots/play-settings.jpg)

![Dependencies](../assets/screenshots/dependencies.jpg)

![Diagnostics](../assets/screenshots/diagnostics.jpg)

## 機能

- **Liquid Glass、1 ページ 1 画面。**下部に浮かぶガラスのバーでホーム、ゲーム、各ページを切り替えます。ボタンにポインタを置くと名前が表示されます。
- **ホーム。**全幅のバナーが 5 秒ごとにゲームを切り替え、「プレイ」でゲームのページを開きます。下のカードには今日のプレイ時間、ゲームごとの引き換えコードとデイリーログイン、アクティビティが並びます。
- **交換コード。**原神、崩壊：スターレイル、ゼンレスゾーンゼロの新しいコードを追加日付きで Prydwen から取得します。クリックするとコード入力済みの公式交換ページが開きます。
- **ゲームごとのページ。**ウインドウ全体のアート、小さめの「プレイ」ボタン、そして設定・アップデート・ファイル検証・ボイスパック・スクリーンショット・祈願/跳躍/信号記録・HoYoLAB 戦績・ログをまとめた ⋯ メニュー。Petit Planet にも対応。
- **祈願・跳躍・信号の記録。**ゲーム内で履歴画面を一度開くと、Gachapon がゲームの保存したリンクを読み取り、バナーごとの回数・天井・★5 を表示します。リンクはログに残しません。
- **Discord ステータス。**プレイ中のゲームを Discord に表示します。プレイ設定で Discord のアプリケーション ID を入れて有効にします。ゼンレスゾーンゼロでは信号の記録から HoYoLAB 公式の記録ページも開けます（ログインは一度だけ）。
- **ガイド付きインストール。**場所、グラフィックと起動オプション、ボイスパック、最後にサイズと必要な依存関係を確認。
- **プレイ設定。**ゲームモード、コントローラ、セッションログ、プレイ中の Mac の動作（スリープしない、ほかのアプリと Gachapon を隠す、ショートカットを実行）。各ゲームのタイルからそのゲーム専用の起動設定（グラフィック、フレームレート上限、Retina、オーバーレイ、追加機能）を開き、足りないものをセットアップします。
- **依存関係。** Wine、DXMT、D3DMetal と追加コンポーネントを 1 ページで管理し、それぞれに用途の説明を表示：バージョン、アップデート（MacGacha の Wine 11.22 を含む）、固定、クリーンアップ。
- **テーマ。** Catppuccin、Tokyo Night、Dracula など9つのカラーテーマを用意。デフォルトの見た目はネイティブのままです。
- **コントローラー。** Gachapon がコントローラーを自動で認識します。L1/R1 でページ切り替え、方向キーでハイライトを移動、×/A で決定、○/B でホームに戻ります。
- **データはローカルに保存。** プレイ時間と設定は Mac の外に出ません。設定のバックアップやプレイ時間の CSV 書き出しができます。
- **負荷の目安。** 各設定の横にある緑・黄・赤の点が、Mac への負担の大きさを示します。
- **お任せ管理。** HoYoverse の公式サーバーからインストール、アップデート、修復、音声パックの取得を行い、Wine、DXMT、D3DMetal も管理します。ダウンロードは一時停止できます。
- **ヘルプとパフォーマンス。** ゲームの問題を Web で検索、既知の問題を確認、不具合を報告し、速度に影響する項目を確認。フレームレート上限で割り切れないリフレッシュレートや、ゲームをブロックする `/etc/hosts` の記述も検出します。
- **診断。** 直近のクラッシュと原因モジュール、イベント数、最近のゲームセッション、検索・絞り込みできるイベント一覧。
- **メニューバーから Quick Play。** プレイ中のランチャーは静止画を表示し、ゲームと GPU を奪い合いません。
- **オプション機能。** Metal パフォーマンスオーバーレイ、『原神』のフレームレート解除、サラウンド。すべて初期設定ではオフです。

## インストール

1. [Releases](https://github.com/silent9669/Gachapon/releases/latest) から `Gachapon-<バージョン>.dmg` をダウンロードして開き、**Gachapon** を**アプリケーション**にドラッグします。
2. アプリを開きます。Gachapon は Apple の公証を受けていないため、macOS は開発元を確認できないと表示します。**完了**をクリックし、**システム設定 → プライバシーとセキュリティ**を開いて**このまま開く**をクリックします。
3. それでもブロックされる場合は、ターミナルで次を実行してからアプリを開き直してください：

```bash
xattr -dr com.apple.quarantine /Applications/Gachapon.app
```

Apple Silicon の Mac と macOS 27 以降が必要です。Rosetta 2 がない場合は初回起動時にインストールを案内します。アップデートはアプリメニューの**アップデートを確認…**から届きます。

## ヘルプ

不具合やアイデアがあれば [issue を作成](https://github.com/silent9669/Gachapon/issues)してください。インストールや起動の問題では、診断バンドルを添付してください：サイドバーの**診断** → **診断バンドルを書き出す…**。パスとトークンは取り除かれます。

## 安全ですか？

自己責任でご利用ください。Wine で動かすため、Gachapon はコミュニティのアンチチートの回避策（jadeite、Steam ランチャーのシム）を使います。これらは HoYoverse の利用規約に反する可能性があり、アカウント停止の恐れがあります。不安な場合は、まず新しい基本無料のアカウントで試してください。『原神』のフレームレート解除のようにゲームのプロセスを変更する機能は初期設定でオフで、オンにする前に警告します。Gachapon は HoYoverse の公式サーバーからのみゲームをダウンロードし、すべてのファイルを検証し、パスワードを求めることはありません。

Gachapon は非公式のプロジェクトで、HoYoverse（COGNOSPHERE）および Apple Inc. とは関係ありません。ゲーム名と商標は各所有者に帰属します。ここにあるコードとドキュメントは AI エージェントの支援で作成されている場合があります。本ソフトウェアは現状のまま、保証なしで提供されます。

## 謝辞

[Wine](https://www.winehq.org) と CodeWeavers · 3Shain の [DXMT](https://github.com/3Shain/dxmt) · mkrsym1 の [jadeite](https://codeberg.org/mkrsym1/jadeite) · 34736384 の [genshin-fps-unlock](https://github.com/34736384/genshin-fps-unlock)（MIT）：フレームレート解除はその手法を使っています · Steam シムの元になった Valve の Proton · Wine 11.20 + D3DMetal ビルドを提供した dbc-hbin · 中国本土でのクラッシュ修正の an-anime-team と Michael Nelson · D3DMetal と Game Porting Toolkit の Apple（Apple の条件が適用され、アプリが同意を求めます）。

## ライセンス

[GNU General Public License v3.0](../LICENSE) の自由ソフトウェアで、第 7(b) 条の追加条件があります（[NOTICE](../NOTICE) を参照）。アプリがダウンロードするコンポーネントとゲームには、それぞれのライセンスがあります。
