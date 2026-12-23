<p align="center"><img src="../assets/icon.png" width="112" alt="Gachapon icon"></p>
<h1 align="center">Gachapon</h1>
<p align="center">Jouez à Genshin Impact, Honkai: Star Rail, Zenless Zone Zero, Honkai Impact 3rd et Petit Planet sur votre Mac.<br>Un lanceur Liquid Glass natif pour Apple Silicon.</p>

[![English](https://img.shields.io/badge/English-555555?style=for-the-badge)](../README.md)
[![Русский](https://img.shields.io/badge/%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-555555?style=for-the-badge)](README.ru.md)
[![Українська](https://img.shields.io/badge/%D0%A3%D0%BA%D1%80%D0%B0%D1%97%D0%BD%D1%81%D1%8C%D0%BA%D0%B0-555555?style=for-the-badge)](README.uk.md)
[![Deutsch](https://img.shields.io/badge/Deutsch-555555?style=for-the-badge)](README.de.md)
[![Français](https://img.shields.io/badge/Fran%C3%A7ais-0078D4?style=for-the-badge)](README.fr.md)
[![简体中文](https://img.shields.io/badge/%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-555555?style=for-the-badge)](README.zh-CN.md)
[![日本語](https://img.shields.io/badge/%E6%97%A5%E6%9C%AC%E8%AA%9E-555555?style=for-the-badge)](README.ja.md)
[![Tiếng Việt](https://img.shields.io/badge/Ti%E1%BA%BFng_Vi%E1%BB%87t-555555?style=for-the-badge)](README.vi.md)

![Gachapon : page de Zenless Zone Zero](../assets/screenshots/launcher.jpg)

<table>
<tr><td><img src="../assets/screenshots/home.jpg" alt="Accueil"></td><td><img src="../assets/screenshots/play-settings.jpg" alt="Réglages de jeu"></td></tr>
<tr><td><img src="../assets/screenshots/game-settings.jpg" alt="Réglages d’un jeu"></td><td><img src="../assets/screenshots/performance.jpg" alt="Aide et performances"></td></tr>
<tr><td><img src="../assets/screenshots/dependencies.jpg" alt="Dépendances"></td><td><img src="../assets/screenshots/diagnostics.jpg" alt="Diagnostic"></td></tr>
</table>

## Fonctionnalités

- **Installer et jouer au même endroit.** Un court guide installe chaque jeu depuis les serveurs officiels de HoYoverse ; mises à jour, réparations et packs de voix suivent.
- **Réglages par jeu, ajustés pour vous.** Cliquez sur l’affiche d’un jeu pour régler les graphismes (D3DMetal ou DXMT), la limite d’images, les graphismes du jeu, la résolution et le plein écran. « Optimiser » règle tout d’après la façon dont chaque jeu a vraiment tourné sur votre Mac.
- **Voyez comment vos jeux tournent.** Gachapon mesure la fréquence d’images de vos sessions et l’affiche dans un graphique, par configuration graphique.
- **Bibliothèques gérées pour vous.** Wine, DXMT et D3DMetal s’installent dans l’app. Un clic les met à jour, et vous pouvez revenir à une version plus ancienne.
- **Historique des vœux, sauts et signaux.** Tirages, pity et 5 étoiles par bannière, lus depuis le lien enregistré par le jeu.
- **Codes et connexion quotidienne.** Les nouveaux codes et la connexion quotidienne de chaque jeu, directement sur l’accueil.
- **Aide en cas de plantage.** Le diagnostic indique ce qui a planté et exporte un paquet à joindre à un rapport de bug.

## Installation

1. Téléchargez `Gachapon-<version>.dmg` depuis [Releases](https://github.com/silent9669/Gachapon/releases/latest), ouvrez-le et faites glisser **Gachapon** dans **Applications**.
2. Ouvrez l'app. macOS indique qu'il ne peut pas vérifier le développeur, car Gachapon n'est pas notarié par Apple. Cliquez sur **Terminé**, ouvrez **Réglages Système → Confidentialité et sécurité** puis cliquez sur **Ouvrir quand même**.
3. Toujours bloquée ? Lancez ceci dans le Terminal, puis rouvrez l'app :

```bash
xattr -dr com.apple.quarantine /Applications/Gachapon.app
```

Ou installez-le avec Homebrew, puis passez à l'étape 2 :

```bash
brew tap silent9669/gachapon https://github.com/silent9669/Gachapon
brew trust silent9669/gachapon
brew install --cask gachapon
```

Nécessite un Mac Apple Silicon sous macOS 27 ou plus récent. Rosetta 2 est proposé au premier lancement s'il manque. Les mises à jour passent par **Rechercher des mises à jour…** dans le menu de l'app.

## Aide

Un bug ou une idée ? [Ouvrez un ticket](https://github.com/silent9669/Gachapon/issues). Pour un souci d'installation ou de lancement, joignez un lot de diagnostic : **Diagnostic** dans la barre du bas → **Exporter le lot de diagnostic…**. Les chemins et jetons en sont retirés.

## Est-ce sûr ?

À vos risques et périls. Pour tourner sous Wine, Gachapon utilise des contournements d'anti-triche de la communauté (jadeite, une couche Steam) qui peuvent enfreindre les conditions d'utilisation de HoYoverse, et un bannissement reste possible. En cas de doute, essayez d'abord avec un nouveau compte gratuit. Les fonctions qui modifient le processus du jeu, comme le déblocage de la fréquence d'images de Genshin Impact, sont désactivées par défaut et vous avertissent avant activation. Gachapon ne télécharge les jeux que depuis les serveurs officiels de HoYoverse, vérifie chaque fichier et ne demande jamais votre mot de passe.

Gachapon est non officiel et sans lien avec HoYoverse (COGNOSPHERE) ni Apple Inc. Les noms de jeux et marques appartiennent à leurs propriétaires. Le code et la documentation peuvent être rédigés avec l'aide d'agents IA. Le logiciel est fourni tel quel, sans garantie.

## Remerciements

[Wine](https://www.winehq.org) et CodeWeavers · [DXMT](https://github.com/3Shain/dxmt) de 3Shain · [jadeite](https://codeberg.org/mkrsym1/jadeite) de mkrsym1 · [genshin-fps-unlock](https://github.com/34736384/genshin-fps-unlock) de 34736384 (MIT), dont le déblocage reprend la méthode · [Collapse Launcher](https://github.com/CollapseLauncher/Collapse) (MIT), dont les formats de réglages documentés servent aux graphismes du jeu · Proton de Valve, source de la couche Steam · dbc-hbin pour les builds Wine 11.20 + D3DMetal · an-anime-team et Michael Nelson pour la correction du plantage en Chine continentale · Apple pour D3DMetal et le Game Porting Toolkit, selon les conditions d'Apple que l'app vous demande d'accepter.

## Licence

Logiciel libre sous [GNU General Public License v3.0](../LICENSE) avec une condition supplémentaire au titre de la section 7(b), voir [NOTICE](../NOTICE). Les composants téléchargés et les jeux ont leurs propres licences.
