<p align="center"><img src="../assets/icon.png" width="112" alt="Gachapon icon"></p>
<h1 align="center">Gachapon</h1>
<p align="center">Jouez à Genshin Impact, Honkai: Star Rail et Zenless Zone Zero sur votre Mac.<br>Un lanceur Liquid Glass natif pour Apple Silicon.</p>

[![English](https://img.shields.io/badge/English-555555?style=for-the-badge)](../README.md)
[![Русский](https://img.shields.io/badge/%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-555555?style=for-the-badge)](README.ru.md)
[![Українська](https://img.shields.io/badge/%D0%A3%D0%BA%D1%80%D0%B0%D1%97%D0%BD%D1%81%D1%8C%D0%BA%D0%B0-555555?style=for-the-badge)](README.uk.md)
[![Deutsch](https://img.shields.io/badge/Deutsch-555555?style=for-the-badge)](README.de.md)
[![Français](https://img.shields.io/badge/Fran%C3%A7ais-0078D4?style=for-the-badge)](README.fr.md)
[![简体中文](https://img.shields.io/badge/%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-555555?style=for-the-badge)](README.zh-CN.md)
[![日本語](https://img.shields.io/badge/%E6%97%A5%E6%9C%AC%E8%AA%9E-555555?style=for-the-badge)](README.ja.md)
[![Tiếng Việt](https://img.shields.io/badge/Ti%E1%BA%BFng_Vi%E1%BB%87t-555555?style=for-the-badge)](README.vi.md)

![Gachapon: Zenless Zone Zero page with the glass navigation bar](../assets/screenshots/launcher.jpg)

![Home](../assets/screenshots/home.jpg)

![Play Settings](../assets/screenshots/play-settings.jpg)

![Dependencies](../assets/screenshots/dependencies.jpg)

![Diagnostics](../assets/screenshots/diagnostics.jpg)

## Fonctionnalités

- **Liquid Glass, tout sur un écran.** Une barre en verre flottante en bas passe de l’accueil à vos jeux et aux pages de l’app. Survolez un bouton pour voir son nom.
- **Accueil.** Une bannière pleine largeur change de jeu toutes les cinq secondes ; Jouer ouvre la page du jeu. En dessous : le temps de jeu du jour, les codes par jeu avec la connexion quotidienne, et votre activité.
- **Codes.** Les nouveaux codes de Genshin Impact, Honkai: Star Rail et Zenless Zone Zero arrivent de Prydwen avec leur date. Un clic ouvre la page officielle avec le code prérempli.
- **Une page par jeu.** L’illustration plein écran, un bouton Jouer compact et un seul menu ⋯ pour les réglages, mises à jour, vérification des fichiers, packs de voix, captures, historique des vœux/sauts/signaux, fiches HoYoLAB et journaux. Petit Planet est inclus.
- **Historique des vœux, sauts et signaux.** Ouvrez une fois l’historique dans le jeu : Gachapon lit le lien enregistré par le jeu et affiche tirages, pity et 5 étoiles par bannière. Le lien n’est jamais journalisé.
- **Statut Discord.** Affiche dans Discord le jeu en cours. Activez-le dans les réglages de jeu avec votre ID d’application Discord. Pour Zenless Zone Zero, l’historique des signaux peut aussi ouvrir la page officielle de HoYoLAB ; connectez-vous une fois.
- **Installation guidée.** Emplacement, graphismes et options de lancement, packs de voix, puis un récapitulatif avec la taille et les dépendances nécessaires.
- **Réglages de jeu.** Mode Jeu, manette, journaux de session et ce que fait votre Mac pendant que vous jouez : rester éveillé, masquer les autres apps et Gachapon, lancer un raccourci. La tuile de chaque jeu ouvre ses propres options de lancement (graphismes, limite d’images, Retina, overlay, extras) et installe ce qui manque.
- **Dépendances.** Une seule page pour Wine, DXMT, D3DMetal et les extras, chacun avec une ligne sur son rôle : versions, mises à jour (dont le Wine 11.22 de MacGacha), épinglage et nettoyage.
- **Thèmes.** Neuf thèmes de couleur facultatifs, comme Catppuccin, Tokyo Night et Dracula. L'apparence par défaut reste native.
- **Manette.** Gachapon détecte votre manette tout seul. L1/R1 changent de page, la croix directionnelle déplace la sélection, Croix/A l'active et Rond/B ramène à l'accueil.
- **Vos données restent en local.** Temps de jeu et réglages ne quittent jamais votre Mac. Sauvegardez vos réglages ou exportez votre temps de jeu en CSV.
- **Estimation de la charge.** Un point vert, jaune ou rouge à côté de chaque réglage indique à quel point il sollicite votre Mac.
- **Tout est géré.** Installation, mises à jour, réparation et voix depuis les serveurs officiels de HoYoverse, plus Wine, DXMT et D3DMetal. Les téléchargements se mettent en pause.
- **Aide et performances.** Cherchez les problèmes d'un jeu sur le web, lisez les problèmes connus, signalez un bug et vérifiez ce qui influe sur la vitesse, dont une fréquence d’écran non divisible par la limite d’images et les entrées `/etc/hosts` qui bloquent le jeu.
- **Diagnostics.** Le dernier plantage avec le module responsable, le nombre d’événements, les sessions de jeu récentes et une liste d’événements filtrable avec recherche.
- **Quick Play dans la barre des menus.** Pendant que vous jouez, le lanceur affiche des images fixes et ne prend pas de GPU au jeu.
- **Extras facultatifs.** Superposition de performances Metal, déblocage de la fréquence d'images de Genshin et son surround. Tout est désactivé par défaut.

## Installation

1. Téléchargez `Gachapon-<version>.dmg` depuis [Releases](https://github.com/silent9669/Gachapon/releases/latest), ouvrez-le et faites glisser **Gachapon** dans **Applications**.
2. Ouvrez l'app. macOS indique qu'il ne peut pas vérifier le développeur, car Gachapon n'est pas notarié par Apple. Cliquez sur **Terminé**, ouvrez **Réglages Système → Confidentialité et sécurité** puis cliquez sur **Ouvrir quand même**.
3. Toujours bloquée ? Lancez ceci dans le Terminal, puis rouvrez l'app :

```bash
xattr -dr com.apple.quarantine /Applications/Gachapon.app
```

Nécessite un Mac Apple Silicon sous macOS 27 ou plus récent. Rosetta 2 est proposé au premier lancement s'il manque. Les mises à jour passent par **Rechercher des mises à jour…** dans le menu de l'app.

## Aide

Un bug ou une idée ? [Ouvrez un ticket](https://github.com/silent9669/Gachapon/issues). Pour un souci d'installation ou de lancement, joignez un lot de diagnostic : **Diagnostic** dans la barre latérale → **Exporter le lot de diagnostic…**. Les chemins et jetons en sont retirés.

## Est-ce sûr ?

À vos risques et périls. Pour tourner sous Wine, Gachapon utilise des contournements d'anti-triche de la communauté (jadeite, une couche Steam) qui peuvent enfreindre les conditions d'utilisation de HoYoverse, et un bannissement reste possible. En cas de doute, essayez d'abord avec un nouveau compte gratuit. Les fonctions qui modifient le processus du jeu, comme le déblocage de la fréquence d'images de Genshin Impact, sont désactivées par défaut et vous avertissent avant activation. Gachapon ne télécharge les jeux que depuis les serveurs officiels de HoYoverse, vérifie chaque fichier et ne demande jamais votre mot de passe.

Gachapon est non officiel et sans lien avec HoYoverse (COGNOSPHERE) ni Apple Inc. Les noms de jeux et marques appartiennent à leurs propriétaires. Le code et la documentation peuvent être rédigés avec l'aide d'agents IA. Le logiciel est fourni tel quel, sans garantie.

## Remerciements

[Wine](https://www.winehq.org) et CodeWeavers · [DXMT](https://github.com/3Shain/dxmt) de 3Shain · [jadeite](https://codeberg.org/mkrsym1/jadeite) de mkrsym1 · [genshin-fps-unlock](https://github.com/34736384/genshin-fps-unlock) de 34736384 (MIT), dont le déblocage reprend la méthode · Proton de Valve, source de la couche Steam · dbc-hbin pour les builds Wine 11.20 + D3DMetal · an-anime-team et Michael Nelson pour la correction du plantage en Chine continentale · Apple pour D3DMetal et le Game Porting Toolkit, selon les conditions d'Apple que l'app vous demande d'accepter.

## Licence

Logiciel libre sous [GNU General Public License v3.0](../LICENSE) avec une condition supplémentaire au titre de la section 7(b), voir [NOTICE](../NOTICE). Les composants téléchargés et les jeux ont leurs propres licences.
