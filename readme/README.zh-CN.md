<p align="center"><img src="../assets/icon.png" width="112" alt="Gachapon icon"></p>
<h1 align="center">Gachapon</h1>
<p align="center">在 Mac 上玩《原神》《崩坏：星穹铁道》《绝区零》《崩坏3》和《星布谷地》。<br>面向 Apple Silicon 的原生 Liquid Glass 启动器。</p>

[![English](https://img.shields.io/badge/English-555555?style=for-the-badge)](../README.md)
[![Русский](https://img.shields.io/badge/%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-555555?style=for-the-badge)](README.ru.md)
[![Українська](https://img.shields.io/badge/%D0%A3%D0%BA%D1%80%D0%B0%D1%97%D0%BD%D1%81%D1%8C%D0%BA%D0%B0-555555?style=for-the-badge)](README.uk.md)
[![Deutsch](https://img.shields.io/badge/Deutsch-555555?style=for-the-badge)](README.de.md)
[![Français](https://img.shields.io/badge/Fran%C3%A7ais-555555?style=for-the-badge)](README.fr.md)
[![简体中文](https://img.shields.io/badge/%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-0078D4?style=for-the-badge)](README.zh-CN.md)
[![日本語](https://img.shields.io/badge/%E6%97%A5%E6%9C%AC%E8%AA%9E-555555?style=for-the-badge)](README.ja.md)
[![Tiếng Việt](https://img.shields.io/badge/Ti%E1%BA%BFng_Vi%E1%BB%87t-555555?style=for-the-badge)](README.vi.md)

![Gachapon：绝区零页面](../assets/screenshots/launcher.jpg)

<table>
<tr><td><img src="../assets/screenshots/home.jpg" alt="主页"></td><td><img src="../assets/screenshots/play-settings.jpg" alt="游玩设置"></td></tr>
<tr><td><img src="../assets/screenshots/game-settings.jpg" alt="单款游戏设置"></td><td><img src="../assets/screenshots/performance.jpg" alt="帮助与性能"></td></tr>
<tr><td><img src="../assets/screenshots/dependencies.jpg" alt="依赖项"></td><td><img src="../assets/screenshots/diagnostics.jpg" alt="诊断"></td></tr>
</table>

## 功能

- **安装和游玩一站搞定。**简短的向导从 HoYoverse 官方服务器安装每款游戏；更新、修复和语音包也在这里。
- **每款游戏单独设置，自动调优。**点击游戏海报即可设置图形（D3DMetal 或 DXMT）、帧率上限、游戏内画质、分辨率和全屏。“优化”会根据每款游戏在你的 Mac 上的实际运行情况一次设好。
- **看清游戏运行表现。**Gachapon 会测量每次游玩的帧率，并按图形方案显示成图表。
- **依赖库轻松管理。**Wine、DXMT 和 D3DMetal 直接在应用内安装，一键更新，也可以换回旧版本。
- **祈愿、跃迁和调频记录。**根据游戏保存的链接，按卡池显示抽数、保底和五星。
- **兑换码和签到。**每款游戏的新兑换码和每日签到都在主页。
- **崩溃排查。**诊断页显示崩溃原因，并可导出附在问题报告里的诊断包。

## 安装

1. 从 [Releases](https://github.com/silent9669/Gachapon/releases/latest) 下载 `Gachapon-<版本>.dmg`，打开后将 **Gachapon** 拖到**应用程序**。
2. 打开应用。macOS 会提示无法验证开发者，因为 Gachapon 未经 Apple 公证。点击**完成**，打开**系统设置 → 隐私与安全性**，点击**仍要打开**。
3. 仍被拦截？在终端运行下面的命令，然后再打开应用：

```bash
xattr -dr com.apple.quarantine /Applications/Gachapon.app
```

也可以用 Homebrew 安装，然后从第 2 步继续：

```bash
brew tap silent9669/gachapon https://github.com/silent9669/Gachapon
brew trust silent9669/gachapon
brew install --cask gachapon
```

需要搭载 Apple Silicon 且系统为 macOS 27 或更高版本的 Mac。缺少 Rosetta 2 时，首次启动会提示安装。更新通过应用菜单中的**检查更新…**获取。

## 帮助

发现问题或有想法？[提交 issue](https://github.com/silent9669/Gachapon/issues)。遇到安装或启动问题时，请附上诊断包：底部栏的**诊断** → **导出诊断包…**。其中的路径和令牌会被移除。

## 安全吗？

使用风险自负。为了在 Wine 下运行，Gachapon 使用社区的反作弊变通方案（jadeite、Steam 启动器垫片），可能违反 HoYoverse 的服务条款，存在封号可能。如果担心，可先用新的免费账号试用。会修改游戏进程的功能（例如《原神》帧率解锁）默认关闭，并在开启前提示风险。Gachapon 只从 HoYoverse 官方服务器下载游戏，校验每个文件，也从不索要你的密码。

Gachapon 是非官方项目，与 HoYoverse（COGNOSPHERE）及 Apple Inc. 无关联。游戏名称和商标归各自所有者所有。此处的代码和文档可能借助 AI 代理编写。软件按现状提供，不提供任何担保。

## 致谢

[Wine](https://www.winehq.org) 与 CodeWeavers · 3Shain 的 [DXMT](https://github.com/3Shain/dxmt) · mkrsym1 的 [jadeite](https://codeberg.org/mkrsym1/jadeite) · 34736384 的 [genshin-fps-unlock](https://github.com/34736384/genshin-fps-unlock)（MIT），帧率解锁采用其方法 · [Collapse Launcher](https://github.com/CollapseLauncher/Collapse)（MIT），游戏内画质使用其公开的设置格式 · Valve 的 Proton，Steam 垫片的来源 · dbc-hbin 提供的 Wine 11.20 + D3DMetal 构建 · an-anime-team 与 Michael Nelson 对中国大陆崩溃问题的修复 · Apple 的 D3DMetal 和 Game Porting Toolkit，适用 Apple 的条款，应用会请你接受。

## 许可证

依据 [GNU General Public License v3.0](../LICENSE) 发布的自由软件，附加第 7(b) 条款，见 [NOTICE](../NOTICE)。应用下载的组件和游戏本身各有其许可证。
