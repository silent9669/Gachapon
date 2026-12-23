<p align="center"><img src="../assets/icon.png" width="112" alt="Gachapon icon"></p>
<h1 align="center">Gachapon</h1>
<p align="center">Играйте в Genshin Impact, Honkai: Star Rail, Zenless Zone Zero, Honkai Impact 3rd и Petit Planet на Mac.<br>Нативный лаунчер Liquid Glass для Apple Silicon.</p>

[![English](https://img.shields.io/badge/English-555555?style=for-the-badge)](../README.md)
[![Русский](https://img.shields.io/badge/%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-0078D4?style=for-the-badge)](README.ru.md)
[![Українська](https://img.shields.io/badge/%D0%A3%D0%BA%D1%80%D0%B0%D1%97%D0%BD%D1%81%D1%8C%D0%BA%D0%B0-555555?style=for-the-badge)](README.uk.md)
[![Deutsch](https://img.shields.io/badge/Deutsch-555555?style=for-the-badge)](README.de.md)
[![Français](https://img.shields.io/badge/Fran%C3%A7ais-555555?style=for-the-badge)](README.fr.md)
[![简体中文](https://img.shields.io/badge/%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-555555?style=for-the-badge)](README.zh-CN.md)
[![日本語](https://img.shields.io/badge/%E6%97%A5%E6%9C%AC%E8%AA%9E-555555?style=for-the-badge)](README.ja.md)
[![Tiếng Việt](https://img.shields.io/badge/Ti%E1%BA%BFng_Vi%E1%BB%87t-555555?style=for-the-badge)](README.vi.md)

![Gachapon: страница Zenless Zone Zero](../assets/screenshots/launcher.jpg)

<table>
<tr><td><img src="../assets/screenshots/home.jpg" alt="Главная"></td><td><img src="../assets/screenshots/play-settings.jpg" alt="Настройки игры"></td></tr>
<tr><td><img src="../assets/screenshots/game-settings.jpg" alt="Настройки одной игры"></td><td><img src="../assets/screenshots/performance.jpg" alt="Помощь и производительность"></td></tr>
<tr><td><img src="../assets/screenshots/dependencies.jpg" alt="Зависимости"></td><td><img src="../assets/screenshots/diagnostics.jpg" alt="Диагностика"></td></tr>
</table>

## Возможности

- **Установка и игра в одном месте.** Короткий мастер устанавливает каждую игру с официальных серверов HoYoverse; обновления, восстановление и озвучка — там же.
- **Настройки для каждой игры — под ваш Mac.** Нажмите на постер игры, чтобы задать графику (D3DMetal или DXMT), ограничение кадров, графику в игре, разрешение и полноэкранный режим. «Оптимизировать» настраивает всё по тому, как каждая игра реально работала на вашем Mac.
- **Видно, как идут игры.** Gachapon измеряет частоту кадров в ваших сеансах и показывает её на графике по вариантам графики.
- **Библиотеки — без хлопот.** Wine, DXMT и D3DMetal устанавливаются прямо в приложении. Обновление — в один клик, и всегда можно вернуться к старой версии.
- **История молитв, прыжков и сигналов.** Крутки, гарант и 5★ по баннерам — по ссылке, которую сохраняет игра.
- **Коды и отметки.** Новые коды обмена и ежедневная отметка для каждой игры прямо на главной.
- **Помощь при вылетах.** Диагностика показывает, что вылетело, и экспортирует пакет для отчёта об ошибке.

## Установка

1. Скачайте `Gachapon-<версия>.dmg` на странице [Releases](https://github.com/silent9669/Gachapon/releases/latest), откройте его и перетащите **Gachapon** в **Программы**.
2. Откройте приложение. macOS сообщит, что не может проверить разработчика: Gachapon не нотаризован Apple. Нажмите **Готово**, откройте **Системные настройки → Конфиденциальность и безопасность** и нажмите **Всё равно открыть**.
3. Всё ещё блокируется? Выполните в Терминале и откройте приложение снова:

```bash
xattr -dr com.apple.quarantine /Applications/Gachapon.app
```

Или установите через Homebrew и продолжите с шага 2:

```bash
brew tap silent9669/gachapon https://github.com/silent9669/Gachapon
brew trust silent9669/gachapon
brew install --cask gachapon
```

Нужен Mac с Apple Silicon и macOS 27 или новее. Если Rosetta 2 нет, её предложат установить при первом запуске. Обновления приходят через **Проверить обновления…** в меню приложения.

## Помощь

Нашли ошибку или есть идея? [Создайте issue](https://github.com/silent9669/Gachapon/issues). При проблемах с установкой или запуском приложите диагностический архив: **Диагностика** на нижней панели → **Экспортировать диагностику…**. Пути и токены из него удаляются.

## Это безопасно?

Используйте на свой риск. Чтобы игры запускались в Wine, Gachapon применяет обходные решения для античита от сообщества (jadeite, прослойка Steam). Они могут противоречить условиям использования HoYoverse, поэтому блокировка аккаунта возможна. Если опасаетесь, сначала попробуйте новый бесплатный аккаунт. Функции, меняющие процесс игры, например разблокировка частоты кадров Genshin Impact, по умолчанию выключены и предупреждают о риске перед включением. Gachapon загружает игры только с официальных серверов HoYoverse, проверяет каждый файл и никогда не просит пароль.

Gachapon — неофициальный проект, не связанный с HoYoverse (COGNOSPHERE) и Apple Inc. Названия игр и товарные знаки принадлежат их владельцам. Код и документация могут создаваться с помощью ИИ-агентов. Программа предоставляется «как есть», без гарантий.

## Благодарности

[Wine](https://www.winehq.org) и CodeWeavers · [DXMT](https://github.com/3Shain/dxmt) (3Shain) · [jadeite](https://codeberg.org/mkrsym1/jadeite) (mkrsym1) · [genshin-fps-unlock](https://github.com/34736384/genshin-fps-unlock) (34736384, MIT): его метод использует разблокировка частоты кадров · [Collapse Launcher](https://github.com/CollapseLauncher/Collapse) (MIT), чьи описанные форматы настроек использует графика в игре · Proton от Valve — источник прослойки Steam · dbc-hbin за сборки Wine 11.20 + D3DMetal · an-anime-team и Michael Nelson за исправление сбоя в материковом Китае · Apple за D3DMetal и Game Porting Toolkit на условиях Apple, которые приложение просит принять.

## Лицензия

Свободное ПО по [GNU General Public License v3.0](../LICENSE) с дополнительным условием по разделу 7(b), см. [NOTICE](../NOTICE). Компоненты, которые приложение скачивает, и сами игры имеют собственные лицензии.
