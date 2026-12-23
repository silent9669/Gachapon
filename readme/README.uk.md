<p align="center"><img src="../assets/icon.png" width="112" alt="Gachapon icon"></p>
<h1 align="center">Gachapon</h1>
<p align="center">Грайте в Genshin Impact, Honkai: Star Rail, Zenless Zone Zero, Honkai Impact 3rd і Petit Planet на Mac.<br>Нативний лаунчер Liquid Glass для Apple Silicon.</p>

[![English](https://img.shields.io/badge/English-555555?style=for-the-badge)](../README.md)
[![Русский](https://img.shields.io/badge/%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-555555?style=for-the-badge)](README.ru.md)
[![Українська](https://img.shields.io/badge/%D0%A3%D0%BA%D1%80%D0%B0%D1%97%D0%BD%D1%81%D1%8C%D0%BA%D0%B0-0078D4?style=for-the-badge)](README.uk.md)
[![Deutsch](https://img.shields.io/badge/Deutsch-555555?style=for-the-badge)](README.de.md)
[![Français](https://img.shields.io/badge/Fran%C3%A7ais-555555?style=for-the-badge)](README.fr.md)
[![简体中文](https://img.shields.io/badge/%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-555555?style=for-the-badge)](README.zh-CN.md)
[![日本語](https://img.shields.io/badge/%E6%97%A5%E6%9C%AC%E8%AA%9E-555555?style=for-the-badge)](README.ja.md)
[![Tiếng Việt](https://img.shields.io/badge/Ti%E1%BA%BFng_Vi%E1%BB%87t-555555?style=for-the-badge)](README.vi.md)

![Gachapon: сторінка Zenless Zone Zero](../assets/screenshots/launcher.jpg)

<table>
<tr><td><img src="../assets/screenshots/home.jpg" alt="Головна"></td><td><img src="../assets/screenshots/play-settings.jpg" alt="Параметри гри"></td></tr>
<tr><td><img src="../assets/screenshots/game-settings.jpg" alt="Параметри однієї гри"></td><td><img src="../assets/screenshots/performance.jpg" alt="Допомога та продуктивність"></td></tr>
<tr><td><img src="../assets/screenshots/dependencies.jpg" alt="Залежності"></td><td><img src="../assets/screenshots/diagnostics.jpg" alt="Діагностика"></td></tr>
</table>

## Можливості

- **Встановлення й гра в одному місці.** Короткий майстер встановлює кожну гру з офіційних серверів HoYoverse; оновлення, відновлення й озвучення — там само.
- **Параметри для кожної гри — під ваш Mac.** Натисніть постер гри, щоб задати графіку (D3DMetal або DXMT), обмеження кадрів, графіку в грі, роздільність та повноекранний режим. «Оптимізувати» налаштовує все за тим, як кожна гра справді працювала на вашому Mac.
- **Видно, як працюють ігри.** Gachapon вимірює частоту кадрів у ваших сеансах і показує її на графіку за варіантами графіки.
- **Бібліотеки — без клопоту.** Wine, DXMT і D3DMetal встановлюються просто в застосунку. Оновлення — одним кліком, і завжди можна повернутися до старішої версії.
- **Історія молитов, стрибків і сигналів.** Крутки, гарант і 5★ за банерами — за посиланням, яке зберігає гра.
- **Коди й відмітки.** Нові коди обміну та щоденна відмітка для кожної гри просто на головній.
- **Допомога під час вильотів.** Діагностика показує, що вилетіло, і експортує пакет для звіту про помилку.

## Встановлення

1. Завантажте `Gachapon-<версія>.dmg` зі сторінки [Releases](https://github.com/silent9669/Gachapon/releases/latest), відкрийте його й перетягніть **Gachapon** до **Програм**.
2. Відкрийте застосунок. macOS повідомить, що не може перевірити розробника: Gachapon не нотаризований Apple. Натисніть **Готово**, відкрийте **Системні налаштування → Конфіденційність і безпека** та натисніть **Усе одно відкрити**.
3. Усе ще блокується? Виконайте в Терміналі й відкрийте застосунок знову:

```bash
xattr -dr com.apple.quarantine /Applications/Gachapon.app
```

Або встановіть через Homebrew і продовжте з кроку 2:

```bash
brew tap silent9669/gachapon https://github.com/silent9669/Gachapon
brew trust silent9669/gachapon
brew install --cask gachapon
```

Потрібен Mac з Apple Silicon і macOS 27 або новіша. Якщо Rosetta 2 немає, її запропонують встановити під час першого запуску. Оновлення надходять через **Перевірити оновлення…** в меню застосунку.

## Допомога

Знайшли помилку чи маєте ідею? [Створіть issue](https://github.com/silent9669/Gachapon/issues). Із проблемами встановлення чи запуску додайте діагностичний архів: **Діагностика** на нижній панелі → **Експортувати діагностику…**. Шляхи й токени з нього вилучаються.

## Це безпечно?

Користуйтеся на власний ризик. Щоб ігри запускалися у Wine, Gachapon застосовує обхідні рішення для античита від спільноти (jadeite, прошарок Steam). Вони можуть суперечити умовам використання HoYoverse, тож блокування облікового запису можливе. Якщо маєте сумніви, спершу спробуйте новий безплатний обліковий запис. Функції, що змінюють процес гри, як-от розблокування частоти кадрів Genshin Impact, типово вимкнені й попереджають про ризик перед увімкненням. Gachapon завантажує ігри лише з офіційних серверів HoYoverse, перевіряє кожен файл і ніколи не просить пароль.

Gachapon — неофіційний проєкт, не пов'язаний із HoYoverse (COGNOSPHERE) та Apple Inc. Назви ігор і торгові марки належать їхнім власникам. Код і документація можуть створюватися за допомогою ШІ-агентів. Програма надається «як є», без гарантій.

## Подяки

[Wine](https://www.winehq.org) і CodeWeavers · [DXMT](https://github.com/3Shain/dxmt) (3Shain) · [jadeite](https://codeberg.org/mkrsym1/jadeite) (mkrsym1) · [genshin-fps-unlock](https://github.com/34736384/genshin-fps-unlock) (34736384, MIT): його метод використовує розблокування частоти кадрів · [Collapse Launcher](https://github.com/CollapseLauncher/Collapse) (MIT), чиї описані формати налаштувань використовує графіка в грі · Proton від Valve — джерело прошарку Steam · dbc-hbin за збірки Wine 11.20 + D3DMetal · an-anime-team і Michael Nelson за виправлення збою в материковому Китаї · Apple за D3DMetal і Game Porting Toolkit на умовах Apple, які застосунок просить прийняти.

## Ліцензія

Вільне ПЗ за [GNU General Public License v3.0](../LICENSE) з додатковою умовою за розділом 7(b), див. [NOTICE](../NOTICE). Компоненти, які застосунок завантажує, та самі ігри мають власні ліцензії.
