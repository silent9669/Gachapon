<p align="center"><img src="../assets/icon.png" width="112" alt="Gachapon icon"></p>
<h1 align="center">Gachapon</h1>
<p align="center">在 Mac 上玩《原神》《崩坏：星穹铁道》和《绝区零》。<br>面向 Apple Silicon 的原生 Liquid Glass 启动器。</p>

[![English](https://img.shields.io/badge/English-555555?style=for-the-badge)](../README.md)
[![Русский](https://img.shields.io/badge/%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-555555?style=for-the-badge)](README.ru.md)
[![Українська](https://img.shields.io/badge/%D0%A3%D0%BA%D1%80%D0%B0%D1%97%D0%BD%D1%81%D1%8C%D0%BA%D0%B0-555555?style=for-the-badge)](README.uk.md)
[![Deutsch](https://img.shields.io/badge/Deutsch-555555?style=for-the-badge)](README.de.md)
[![Français](https://img.shields.io/badge/Fran%C3%A7ais-555555?style=for-the-badge)](README.fr.md)
[![简体中文](https://img.shields.io/badge/%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-0078D4?style=for-the-badge)](README.zh-CN.md)
[![日本語](https://img.shields.io/badge/%E6%97%A5%E6%9C%AC%E8%AA%9E-555555?style=for-the-badge)](README.ja.md)
[![Tiếng Việt](https://img.shields.io/badge/Ti%E1%BA%BFng_Vi%E1%BB%87t-555555?style=for-the-badge)](README.vi.md)

![Gachapon: Zenless Zone Zero page with the glass navigation bar](../assets/screenshots/launcher.jpg)

![Home](../assets/screenshots/home.jpg)

![Play Settings](../assets/screenshots/play-settings.jpg)

![Dependencies](../assets/screenshots/dependencies.jpg)

![Diagnostics](../assets/screenshots/diagnostics.jpg)

## 功能

- **Liquid Glass，一页一屏。**底部悬浮的玻璃栏在主页、游戏和各页面间切换。把指针放在按钮上即可看到名称。
- **主页。**全宽横幅每五秒切换一个游戏，点“开始游戏”进入游戏页面。下方卡片显示今日游玩时间、按游戏分类的兑换码与每日签到，以及你的活跃度。
- **兑换码。**从 Prydwen 获取原神、崩坏：星穹铁道和绝区零的新兑换码及其添加日期。点按一下即可打开官方兑换页面并自动填好兑换码。
- **每个游戏一个页面。**全窗口美术图、小巧的“开始游戏”按钮和一个 ⋯ 菜单：设置、更新、校验文件、语音包、截图、祈愿/跃迁/调频记录、HoYoLAB 战绩和日志。也支持 Petit Planet。
- **祈愿、跃迁和调频记录。**在游戏中打开一次记录页面，Gachapon 会读取游戏保存的链接，按卡池显示抽数、保底和五星。链接绝不会写入日志。
- **Discord 状态。**在 Discord 中显示你正在玩的游戏。在游玩设置中填入你的 Discord 应用程序 ID 即可开启。绝区零的信号搜寻记录还可以打开 HoYoLAB 官方记录页，只需登录一次。
- **引导式安装。**依次选择位置、图形与启动选项、语音包，最后确认大小和所需依赖项。
- **游玩设置。**游戏模式、手柄、会话日志，以及游玩时 Mac 的行为：保持唤醒、隐藏其他 App 和 Gachapon、运行快捷指令。每个游戏的卡片打开它自己的启动设置（图形、帧率上限、Retina、性能浮层、附加功能），并安装缺少的组件。
- **依赖项。** 在一个页面管理 Wine、DXMT、D3DMetal 和附加组件，每项都有一行用途说明：版本、更新（包括 MacGacha 的 Wine 11.22）、固定版本和清理。
- **主题。** 九种可选配色主题，如 Catppuccin、Tokyo Night 和 Dracula。默认外观保持原生风格。
- **手柄。** Gachapon 会自动识别手柄。L1/R1 切换页面，方向键移动高亮，×/A 确认，○/B 返回主页。
- **数据保留在本地。** 游戏时长和设置不会离开你的 Mac。可备份设置或将游戏时长导出为 CSV。
- **负载估算。** 每项设置旁的绿、黄、红圆点显示它对 Mac 的负担有多大。
- **全程托管。** 从 HoYoverse 官方服务器安装、更新、修复和下载语音包，并管理 Wine、DXMT 与 D3DMetal。下载可暂停和继续。
- **帮助与性能。** 在网上搜索游戏问题、查看已知问题、报告错误，并检查影响速度的因素，包括无法整除帧率上限的显示器刷新率，以及阻挡游戏的 `/etc/hosts` 条目。
- **诊断。** 最近一次崩溃及其出错模块、事件统计、最近的游戏会话，以及可搜索、可筛选的事件列表。
- **菜单栏 Quick Play。** 游戏运行时启动器只显示静态图片，不与游戏争用 GPU。
- **可选扩展。** Metal 性能悬浮层、《原神》帧率解锁和环绕声，默认全部关闭。

## 安装

1. 从 [Releases](https://github.com/silent9669/Gachapon/releases/latest) 下载 `Gachapon-<版本>.dmg`，打开后将 **Gachapon** 拖到**应用程序**。
2. 打开应用。macOS 会提示无法验证开发者，因为 Gachapon 未经 Apple 公证。点击**完成**，打开**系统设置 → 隐私与安全性**，点击**仍要打开**。
3. 仍被拦截？在终端运行下面的命令，然后再打开应用：

```bash
xattr -dr com.apple.quarantine /Applications/Gachapon.app
```

需要搭载 Apple Silicon 且系统为 macOS 27 或更高版本的 Mac。缺少 Rosetta 2 时，首次启动会提示安装。更新通过应用菜单中的**检查更新…**获取。

## 帮助

发现问题或有想法？[提交 issue](https://github.com/silent9669/Gachapon/issues)。遇到安装或启动问题时，请附上诊断包：侧边栏的**诊断** → **导出诊断包…**。其中的路径和令牌会被移除。

## 安全吗？

使用风险自负。为了在 Wine 下运行，Gachapon 使用社区的反作弊变通方案（jadeite、Steam 启动器垫片），可能违反 HoYoverse 的服务条款，存在封号可能。如果担心，可先用新的免费账号试用。会修改游戏进程的功能（例如《原神》帧率解锁）默认关闭，并在开启前提示风险。Gachapon 只从 HoYoverse 官方服务器下载游戏，校验每个文件，也从不索要你的密码。

Gachapon 是非官方项目，与 HoYoverse（COGNOSPHERE）及 Apple Inc. 无关联。游戏名称和商标归各自所有者所有。此处的代码和文档可能借助 AI 代理编写。软件按现状提供，不提供任何担保。

## 致谢

[Wine](https://www.winehq.org) 与 CodeWeavers · 3Shain 的 [DXMT](https://github.com/3Shain/dxmt) · mkrsym1 的 [jadeite](https://codeberg.org/mkrsym1/jadeite) · 34736384 的 [genshin-fps-unlock](https://github.com/34736384/genshin-fps-unlock)（MIT），帧率解锁采用其方法 · Valve 的 Proton，Steam 垫片的来源 · dbc-hbin 提供的 Wine 11.20 + D3DMetal 构建 · an-anime-team 与 Michael Nelson 对中国大陆崩溃问题的修复 · Apple 的 D3DMetal 和 Game Porting Toolkit，适用 Apple 的条款，应用会请你接受。

## 许可证

依据 [GNU General Public License v3.0](../LICENSE) 发布的自由软件，附加第 7(b) 条款，见 [NOTICE](../NOTICE)。应用下载的组件和游戏本身各有其许可证。
