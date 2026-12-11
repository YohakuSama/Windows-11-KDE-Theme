<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">Une expérience de bureau inspirée de Windows 11 26H2, fondée sur les services natifs de KDE Plasma.</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases"><img src="https://img.shields.io/github/v/release/YohakuSama/Windows-11-KDE-Theme?color=0078D4&style=flat-square" alt="Latest release" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0" /></a>
  <a href="https://kde.org/plasma-desktop/"><img src="https://img.shields.io/badge/KDE%20Plasma-6.8-1D99F3?style=flat-square&logo=kde&logoColor=white" alt="KDE Plasma 6.8" /></a>
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/stargazers"><img src="https://img.shields.io/github/stars/YohakuSama/Windows-11-KDE-Theme?style=flat-square&logo=github" alt="GitHub Stars" /></a>
</p>

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Русский](README.ru.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · **Français** · [Español](README.es.md) · [Português (Brasil)](README.pt-BR.md) · [Italiano](README.it.md)

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest">Télécharger</a> ·
  <a href="#installation">Installation</a> ·
  <a href="#dépannage">Dépannage</a> ·
  <a href="../../CHANGELOG.md">Notes de version</a> ·
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">Signaler un problème</a>
</p>

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/Telegram-Rejoindre%20le%20groupe%20-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Rejoindre le groupe Telegram" /></a>
</p>

![Bureau](../../docs/screenshots/desktop.png)

Windows 11 Theme for KDE Plasma est un thème de bureau complet qui associe des composants d'interface, des extensions natives et des ressources graphiques. Plasma et KWin continuent de gérer le bureau et les applications KDE. La version 2.0.0 unifie la préparation des paquets pour plusieurs distributions. Les modes clair et sombre sont inclus dans un seul paquet.

## Fonctionnalités

- **Démarrer et recherche :** applications épinglées, recommandations, liste des applications, recherche de fichiers et d'applications, menus de compte et d'alimentation, actions contextuelles.
- **Barre des tâches :** applications épinglées et ouvertes, groupes de fenêtres, aperçus, badges et progression, commandes multimédias, listes de raccourcis, vue des tâches et affichage du bureau.
- **Zone de notification et paramètres rapides :** icônes masquées, Wi-Fi, Bluetooth, volume, microphone, luminosité, batterie, médias, méthodes de saisie et périphériques amovibles, via les services KDE.
- **Notifications et calendrier :** bannières, historique et actions, indicateur de notification, calendrier, fuseaux horaires, mode Ne pas déranger et sessions de concentration.
- **Outils du bureau :** historique du presse-papiers, sélecteur d'émojis, dialogue Exécuter et menu contextuel du bureau.
- **Gestion des fenêtres :** Alt+Tab, Snap Layouts, raccourcis d'ancrage, décorations, coins arrondis, ombres et affichages du volume et de la luminosité (OSD).
- **Apparence :** styles Plasma et Qt/Kvantum coordonnés, palettes claires et sombres, couleur d'accentuation issue du fond d'écran, matériaux inspirés de Mica et Acrylic, pictogrammes système, fonds d'écran, curseurs, polices et sons. Les identités des applications et de la configuration du système KDE restent natives ; adaptation limitée de certains boutons de barre de titre GTK.
- **Session :** écran de verrouillage natif de KDE et animation d'accueil KSplash après authentification. Le gestionnaire de connexion, l'animation de démarrage et les profils du navigateur restent inchangés.
- **Intégration :** raccourcis de type Windows, lancement d'applications et services KDE de réseau, médias, notifications et périphériques ; interface en 11 langues.

Certains réglages de Dolphin et Konsole sont adaptés au thème ; leurs fonctionnalités restent celles des applications KDE.

## Raccourcis clavier

Les raccourcis sont configurés si les composants correspondants sont disponibles. Un raccourci déjà attribué ou une application KDE absente peut empêcher son enregistrement.

| Raccourci | Action |
| --- | --- |
| `Win (Meta)` | Menu Démarrer |
| `Win + S` | Recherche |
| `Win + A` | Paramètres rapides |
| `Win + N` | Notifications et calendrier |
| `Win + V` | Presse-papiers et émojis |
| `Win + R` | Exécuter |
| `Win + L` | Verrouillage |
| `Win + Tab / Alt + Tab` | Vue des tâches / changement de fenêtre |
| `Win + Z` | Snap Layouts |
| `Win + X` | Menu de liens rapides |
| `Win + Up / Down` | Ancrer, agrandir, restaurer ou réduire |
| `Win + D / Win + M` | Afficher le bureau / réduire toutes les fenêtres |
| `Ctrl + Shift + Esc` | Moniteur système |
| `PrtSc / Win + Shift + S` | Capture de zone (Spectacle) |

## Prérequis

Le bureau cible est KDE Plasma 6.8 sous Wayland. Les extensions natives prévoient des chemins de compatibilité KWin 6.6 à 6.8, mais doivent être compilées avec une ABI compatible avec les versions de Plasma, KWin et Qt installées. Choisissez le paquet adapté à votre distribution et à votre architecture. Les sept constructions CI concernent des distributions x86_64 classiques, et non tous les systèmes dérivés, GPU ou systèmes immuables. X11 n'est pas la cible. Les commandes DNF ordinaires ci-dessous ne conviennent pas à Fedora Kinoite ni aux autres systèmes atomiques ; l'installation rpm-ostree n'a pas été validée.

## Installation

Privilégiez le paquet natif. Le thème ne se limite pas à des fichiers graphiques : il contient des extensions Plasma/KWin compilées. Le gestionnaire de paquets gère les fichiers système, les dépendances, les mises à jour et la suppression. La commande `windows-11-kde-theme` gère séparément vos réglages et leurs sauvegardes. Installer le paquet ne suffit pas à activer le thème. Ne superposez pas le paquet natif et l'installation par script.

Pour passer d'une ancienne installation par script au paquet natif, restaurez d'abord le bureau et retirez l'ancien thème avec son script de désinstallation, puis installez le paquet. N'utilisez pas l'ancien désinstalleur sur un paquet natif déjà actif.

### 1. Installer le paquet natif

Depuis la [dernière version publiée](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest), téléchargez le paquet correspondant à votre système ainsi que `SHA256SUMS`. Ouvrez un terminal dans le dossier de téléchargement et vérifiez les fichiers :

```bash
sha256sum --ignore-missing -c SHA256SUMS
```

Assurez-vous que le paquet choisi est marqué OK. Si l'empreinte ne correspond pas, téléchargez-le à nouveau. Les noms ci-dessous correspondent à des exemples pour 2.0.0 : utilisez le nom exact de l'asset téléchargé s'il diffère. N'exécutez que la commande de votre distribution.

| Distribution | Commande |
| --- | --- |
| Fedora 44 | `sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc44.x86_64.rpm` |
| Fedora 45 | `sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc45.x86_64.rpm` |
| Arch Linux | `sudo pacman -U ./windows-11-kde-theme-2.0.0-1-x86_64.pkg.tar.zst` |
| openSUSE Tumbleweed | `sudo zypper install ./windows-11-kde-theme-2.0.0-1.suse.x86_64.rpm` |
| Debian (forky / sid) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+debian_amd64.deb` |
| Ubuntu (rolling) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+ubuntu_amd64.deb` |
| KDE neon (User Edition) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+neon_amd64.deb` |

Pour une installation normale, choisissez le paquet principal `windows-11-kde-theme`. Les fichiers `-debug` et `-dbgsym` contiennent des symboles de débogage et ne remplacent pas le paquet principal.

Les DEB Debian, Ubuntu et KDE neon ne sont pas interchangeables, pas plus que les RPM Fedora 44 et 45. Si aucun paquet compatible n'est disponible, construisez-le selon le [guide détaillé](REFERENCE.md) ou choisissez le script source sur une distribution classique compatible. Ne désactivez pas les vérifications de dépendances.

### NixOS

Sous NixOS, utilisez Nix Profile ou un module déclaratif ; le script générique refuse cette distribution. Pour un profil utilisateur, exécutez ces commandes dans Bash afin de compiler les extensions avec la révision nixpkgs du système en cours :

```bash
revision="$(nixos-version --json | sed -n 's/.*"nixpkgsRevision"[[:space:]]*:[[:space:]]*"\([0-9a-f]\{40\}\)".*/\1/p')"
test -n "$revision" && nix profile install \
  --override-input nixpkgs "github:NixOS/nixpkgs/$revision" \
  "github:YohakuSama/Windows-11-KDE-Theme/v2.0.0#windows-11-kde-theme"
```

Pour une installation déclarative, ajoutez `github:YohakuSama/Windows-11-KDE-Theme/v2.0.0` aux entrées de votre flake, faites suivre son entrée nixpkgs par celle du système et importez `nixosModules.windows-modern` (ou `homeModules.windows-modern` avec Home Manager). Dans le module approprié :

```nix
windowsModern = {
  enable = true;
  flavor = "dark";
};
```

Reconstruisez NixOS ou Home Manager selon votre procédure habituelle. Le paquet système NixOS et le profil nécessitent l'activation utilisateur ; les réglages gérés par Home Manager restent sous son contrôle et ne doivent pas être activés en parallèle avec la CLI. Après une mise à jour de NixOS, reconstruisez le profil avec la révision nixpkgs courante. Voir le [guide](REFERENCE.md) pour les options.

### Autre méthode : installation depuis les sources

Sur une distribution classique compatible sans paquet approprié, récupérez les sources du tag stable. Le script construit, installe et applique le thème. Lancez-le depuis votre compte de bureau, sans être root ; les droits nécessaires aux composants système seront demandés ponctuellement.

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all --dark
```

Utilisez `--light` pour le mode clair. Conservez ce répertoire pour la désinstallation. Si un composant échoue, corrigez l'erreur avant de relancer le script, ou utilisez la procédure de restauration. Une installation partielle n'est pas une réussite. N'utilisez pas cette méthode sous NixOS ni sur un système immuable.

### 2. Activer le thème après installation du paquet

Dans votre session Plasma ouverte, exécutez cette commande une fois en tant qu'utilisateur normal, sans sudo. La première activation sauvegarde la configuration d'origine.

```bash
windows-11-kde-theme apply --dark
```

Remplacez `--dark` par `--light` pour le mode clair. Ajoutez `--no-layout-reset` pour conserver vos panneaux. Déconnectez-vous puis reconnectez-vous afin de charger les extensions natives de Plasma et KWin. Le script source applique déjà le thème.

## Mises à jour et utilisation quotidienne

Installez d'abord la nouvelle version du paquet natif avec le gestionnaire de paquets, puis synchronisez vos réglages avec `upgrade`. La sauvegarde d'origine est conservée. Ces commandes s'exécutent sans sudo :

| Commande | Effet |
| --- | --- |
| `windows-11-kde-theme upgrade` | Synchroniser les réglages après mise à jour, sans écraser la disposition ni la sauvegarde d'origine. |
| `windows-11-kde-theme mode light` / `windows-11-kde-theme mode dark` | Basculer entre les modes clair et sombre. |
| `windows-11-kde-theme transparency off` / `windows-11-kde-theme transparency on` | Désactiver ou réactiver la transparence Mica/Acrylic gérée par le thème. |
| `windows-11-kde-theme status` / `windows-11-kde-theme --version` | Afficher la version, l'état utilisateur et le chemin des extensions. |
| `windows-11-kde-theme deactivate` | Revenir temporairement à Breeze en conservant la sauvegarde. |
| `windows-11-kde-theme backups` | Lister les sauvegardes de configuration. |

Les sous-commandes abrégées doivent être précédées de `windows-11-kde-theme`. Vous pouvez aussi choisir Windows 11 Light/Dark dans Configuration du système → Couleurs. Déconnectez-vous après une mise à jour des extensions, puis reconnectez-vous. Avec NixOS déclaratif, utilisez `windowsModern.flavor` et `windowsModern.transparency.enable` ; mettez à jour l'entrée du flake et reconstruisez. Pour une installation par script, utilisez le script de la version voulue plutôt qu'un paquet natif par-dessus.

## Dépannage

- **Paquet introuvable ou dépendances non satisfaites :** vérifiez distribution, architecture, versions de Plasma/KWin/Qt et fichier choisi. Utilisez les dépôts adaptés ou construisez pour votre bureau. Ne contournez pas les contrôles de dépendances.
- **Le bureau n'a pas changé :** vérifiez `windows-11-kde-theme status`, activez le thème en tant qu'utilisateur du bureau puis reconnectez-vous. Vérifiez que la session est Wayland ; si seule la disposition diffère, contrôlez l'option `--no-layout-reset`.
- **Composants manquants, extension impossible à charger ou ancienne apparence :** recherchez une incompatibilité ABI ou un mélange d'installations anciennes et natives. Installez le paquet approprié, lancez `windows-11-kde-theme upgrade` puis reconnectez-vous. Sous NixOS, reconstruisez avec le nixpkgs du système.
- **Fenêtres contextuelles noires ou transparence défectueuse :** essayez `windows-11-kde-theme transparency off`. Si nécessaire, utilisez `deactivate` ou restaurez le bureau d'origine. Ne supprimez pas tout le dossier de configuration KDE.
- **Script interrompu :** identifiez le composant en échec, conservez les sources et les sauvegardes. Corrigez la cause puis relancez, ou désinstallez avec le script de la même version.

Pour préparer un rapport de bug, relevez ces informations dans la session concernée (status est prévu pour le paquet natif) :

```bash
cat /etc/os-release
uname -m
echo "$XDG_SESSION_TYPE"
plasmashell --version
kwin_wayland --version
windows-11-kde-theme status
journalctl --user -b -n 200 --no-pager
```

Dans [GitHub Issues](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues), indiquez la commande et l'erreur, la version du thème, la distribution, les versions du bureau, le GPU/pilote, la résolution et l'échelle, les étapes de reproduction et une capture ou un journal. Retirez les données personnelles et identifiants. Si le bureau ne démarre plus, préservez les sauvegardes et signalez l'échec de démarrage au lieu d'effacer `~/.config`.

## Désinstaller et retrouver le bureau d'origine

Pour les paquets natifs et profils Nix impératifs, restaurez d'abord les réglages d'origine depuis le compte utilisateur, tant que la CLI est encore installée. Listez les sauvegardes si nécessaire :

```bash
windows-11-kde-theme backups
windows-11-kde-theme restore
```

Une fois la restauration réussie, supprimez uniquement le paquet correspondant à votre méthode d'installation :

| Distribution | Commande |
| --- | --- |
| Fedora | `sudo dnf remove windows-11-kde-theme` |
| Arch Linux | `sudo pacman -R windows-11-kde-theme` |
| openSUSE | `sudo zypper remove windows-11-kde-theme` |
| Debian / Ubuntu / KDE neon | `sudo apt purge windows-11-kde-theme` |
| Nix Profile | `nix profile remove windows-11-kde-theme` |

Pour Nix Profile, consultez `nix profile list` et utilisez le nom réel de l'entrée. Pour une installation déclarative, désactivez ou retirez le module puis reconstruisez. Si vous aviez activé le thème avec la CLI, restaurez avant de supprimer le paquet. Modifiez les réglages de Home Manager dans sa configuration déclarative.

Si le paquet natif a déjà été supprimé, tentez d'exécuter le script de récupération créé lors de l'activation, s'il existe :

```bash
~/.local/share/windows-modern/recovery/restore-desktop.sh
```

Si vous avez utilisé `install.sh`, placez-vous plutôt dans les sources de la même version, lancez le script de désinstallation et suivez la demande de restauration :

```bash
bash uninstall.sh all
```

Pour restaurer ensuite une sauvegarde conservée ou choisir un instantané :

```bash
bash uninstall.sh --list-backups
bash uninstall.sh --restore
```

La CLI native accepte aussi `restore BACKUP_ID` après `backups`. Déconnectez-vous puis reconnectez-vous après restauration. Conservez les sauvegardes jusqu'à confirmation que le bureau d'origine fonctionne. En cas d'échec ou d'absence de sauvegarde, gardez les fichiers et signalez le problème.

### Migration depuis les anciens composants facultatifs

Si vous avez installé l'ancien greeter PLM modifié, rétablissez le paquet de votre distribution en suivant la [procédure de récupération](REFERENCE.md#legacy-component-recovery). Avant de passer à ces sources, retirez `windowsModern.login.enable` et `windowsModern.boot.plymouth.enable` de votre configuration Nix et rétablissez les réglages Plymouth d'origine. Si vous aviez ajouté manuellement la feuille de style Firefox, restaurez votre sauvegarde de `chrome/userChrome.css` ou retirez uniquement les règles ajoutées, puis redémarrez Firefox. L'activation et la désinstallation normales du thème ne modifient ni ces composants système ni les profils du navigateur.

## Captures d'écran

| Clair | Sombre |
| :---: | :---: |
| ![Bureau](../../docs/screenshots/desktop-light.png) | ![Bureau](../../docs/screenshots/desktop.png) |
| ![Menu Démarrer](../../docs/screenshots/start-menu-light.png) | ![Menu Démarrer](../../docs/screenshots/start-menu.png) |
| ![Recherche](../../docs/screenshots/search-light.png) | ![Recherche](../../docs/screenshots/search.png) |
| ![Paramètres rapides](../../docs/screenshots/quick-settings-light.png) | ![Paramètres rapides](../../docs/screenshots/quick-settings.png) |
| ![Notifications et calendrier](../../docs/screenshots/notifications-calendar-light.png) | ![Notifications et calendrier](../../docs/screenshots/notifications-calendar.png) |

Les captures illustrent le design. Le rendu dépend du compositeur, du GPU et de la mise à l'échelle. La [base de préparation 2.0.0](https://github.com/YohakuSama/Windows-11-KDE-Theme/actions/runs/48790357036) a réussi le contrôle du dépôt et les sept constructions de paquets natifs ; ces résultats ne valident pas tous les usages réels, NixOS ni les systèmes atomiques.

## Documentation et communauté

- [Guide détaillé de construction, installation et récupération (anglais)](REFERENCE.md)
- [Notes de version](../../CHANGELOG.md)
- [Documentation de développement](../../docs/README.md)
- [Registre de qualité](../../docs/PROJECT_QUALITY_LEDGER.md)
- [Signaler un problème](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues) · [Telegram](https://t.me/PretendWin11)

Les rapports de bugs reproductibles et les contributions sont bienvenus. Avant de modifier le code, consultez les [règles de développement](../../AGENTS.md) et le registre de qualité.

## Licence et crédits

Le code du thème est publié sous [GPL-3.0](../../LICENSE). Les ressources tierces, ainsi que les illustrations, polices et sons Microsoft, restent soumis à leurs propres conditions : voir [ATTRIBUTION.md](../../ATTRIBUTION.md) et les [mentions amont](../UPSTREAM.md). Ce projet indépendant n'est affilié ni à Microsoft ni à KDE.
