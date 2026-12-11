<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">Ein von Windows 11 26H2 inspiriertes Desktop-Erlebnis auf Basis der nativen KDE-Dienste.</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases"><img src="https://img.shields.io/github/v/release/YohakuSama/Windows-11-KDE-Theme?color=0078D4&style=flat-square" alt="Latest release" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0" /></a>
  <a href="https://kde.org/plasma-desktop/"><img src="https://img.shields.io/badge/KDE%20Plasma-6.8-1D99F3?style=flat-square&logo=kde&logoColor=white" alt="KDE Plasma 6.8" /></a>
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/stargazers"><img src="https://img.shields.io/github/stars/YohakuSama/Windows-11-KDE-Theme?style=flat-square&logo=github" alt="GitHub Stars" /></a>
</p>

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Русский](README.ru.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · **Deutsch** · [Français](README.fr.md) · [Español](README.es.md) · [Português (Brasil)](README.pt-BR.md) · [Italiano](README.it.md)

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest">Download</a> ·
  <a href="#installation">Installation</a> ·
  <a href="#fehlerbehebung">Fehlerbehebung</a> ·
  <a href="../../CHANGELOG.md">Änderungsprotokoll</a> ·
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">Fehler melden</a>
</p>

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/Telegram-Gruppe%20beitreten-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Telegram-Gruppe beitreten" /></a>
</p>

![Desktop](../../docs/screenshots/desktop.png)

Das Windows 11 Theme für KDE Plasma umfasst mehr als Farben und Symbole: Es verbindet die Oberfläche mit nativen Plasma- und KWin-Erweiterungen. Die vorhandenen KDE-Anwendungen und Systemdienste bleiben erhalten. Version 2.0.0 vereinheitlicht die Paketierung für mehrere Distributionen. Ein Paket enthält sowohl das helle als auch das dunkle Design.

## Funktionsumfang

- **Startmenü und Suche:** angeheftete und empfohlene Einträge, alle Anwendungen, Datei- und Anwendungssuche, Konto- und Energiemenü sowie Kontextaktionen.
- **Taskleiste:** angeheftete und laufende Anwendungen, Fenstergruppen, Vorschauen, Fortschrittsanzeigen und Badges, Mediensteuerung, Sprunglisten, Aufgabenansicht und Desktop anzeigen.
- **Systemabschnitt und Schnelleinstellungen:** ausgeblendete Symbole, WLAN, Bluetooth, Lautstärke, Mikrofon, Helligkeit, Akku, Medien, Eingabemethoden und Wechseldatenträger über KDE-Dienste.
- **Benachrichtigungen und Kalender:** Einblendungen, Verlauf und Aktionen, Benachrichtigungsanzeige, Kalender, Zeitzonen, Nicht stören und Fokussitzungen.
- **Desktop-Werkzeuge:** Zwischenablageverlauf, Emoji-Auswahl, Ausführen-Dialog und Desktop-Kontextmenü.
- **Fensterverwaltung:** Alt+Tab, Snap Layouts, Tastenkürzel zum Anordnen von Fenstern, Fensterdekorationen, abgerundete Ecken, Schatten und Lautstärke-/Helligkeitsanzeigen (OSD).
- **Erscheinungsbild:** abgestimmte Plasma- und Qt/Kvantum-Stile, helle und dunkle Farbschemata, hintergrundabhängige Akzentfarben, Mica- und Acrylic-inspirierte Materialien, Systemsymbole, Hintergrundbilder, Mauszeiger, Schriften und Klänge. Anwendungs- und Systemeinstellungssymbole bleiben bei Bedarf KDE-eigen; ausgewählte GTK-Titelleistenschaltflächen werden begrenzt angepasst.
- **Sitzung:** der native KDE-Sperrbildschirm und die KSplash-Begrüßungsanimation nach erfolgreicher Anmeldung. Anmeldemanager, Bootanimation und Browserprofile bleiben unverändert.
- **Integration:** Windows-ähnliche Tastenkürzel, native KDE-Anwendungsstarts, Netzwerk-, Medien-, Benachrichtigungs- und Gerätefunktionen sowie 11 Oberflächensprachen.

Ausgewählte Einstellungen von Dolphin und Konsole werden an das Design angepasst; die Anwendungen behalten ihre native Funktionalität.

## Tastenkürzel

Die Kürzel werden eingerichtet, wenn die entsprechenden Komponenten verfügbar sind. Bereits belegte Kürzel oder fehlende KDE-Anwendungen können die Registrierung verhindern.

| Tastenkürzel | Aktion |
| --- | --- |
| `Win (Meta)` | Startmenü |
| `Win + S` | Suche |
| `Win + A` | Schnelleinstellungen |
| `Win + N` | Benachrichtigungen und Kalender |
| `Win + V` | Zwischenablage und Emojis |
| `Win + R` | Ausführen |
| `Win + L` | Sperrbildschirm |
| `Win + Tab / Alt + Tab` | Aufgabenansicht / Fensterwechsel |
| `Win + Z` | Snap Layouts |
| `Win + X` | Schnellzugriffsmenü |
| `Win + Up / Down` | Fenster anordnen, maximieren, wiederherstellen oder minimieren |
| `Win + D / Win + M` | Desktop anzeigen / alle Fenster minimieren |
| `Ctrl + Shift + Esc` | Systemmonitor |
| `PrtSc / Win + Shift + S` | Bereichsaufnahme (Spectacle) |

## Voraussetzungen

Zielumgebung ist KDE Plasma 6.8 unter Wayland. Die nativen Erweiterungen enthalten Kompatibilitätspfade für KWin 6.6–6.8, müssen aber zur ABI der installierten Plasma-, KWin- und Qt-Versionen passen. Wähle ein Paket für deine Distribution und CPU-Architektur. Die sieben CI-Paketbauten decken herkömmliche x86_64-Systeme ab, nicht jede Ableitung, Grafikkarte oder unveränderliche Distribution. X11 ist nicht vorgesehen. Für Fedora Kinoite und andere atomare Systeme gelten die folgenden DNF-Anweisungen nicht; die Installation über rpm-ostree ist nicht validiert.

## Installation

Verwende möglichst ein natives Paket. Das Design benötigt kompilierte Plasma-/KWin-Erweiterungen, nicht nur kopierte Grafikdateien. Der Paketmanager verwaltet Systemdateien, Abhängigkeiten, Updates und Deinstallation. Das Programm `windows-11-kde-theme` verwaltet getrennt davon die Einstellungen und Sicherungen des angemeldeten Benutzers. Nach der Paketinstallation muss das Design aktiviert werden. Vermische die Paketinstallation nicht mit der Skriptinstallation.

Beim Wechsel von einer älteren Skriptinstallation stelle zuerst mit dem zugehörigen Deinstallationsskript den Desktop wieder her und entferne das alte Design. Installiere danach das native Paket. Verwende den alten Uninstaller nicht auf einer bereits aktiven Paketinstallation.

### 1. Natives Paket installieren

Lade auf der [Release-Seite](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest) das passende Paket und `SHA256SUMS` herunter. Öffne ein Terminal im Download-Verzeichnis und prüfe die Datei:

```bash
sha256sum --ignore-missing -c SHA256SUMS
```

Das ausgewählte Paket muss mit OK bestätigt werden. Bei einer abweichenden Prüfsumme erneut herunterladen. Die Dateinamen sind Beispiele für 2.0.0; verwende gegebenenfalls den tatsächlichen Dateinamen. Führe nur den Befehl für deine Distribution aus.

| Distribution | Befehl |
| --- | --- |
| Fedora 44 | `sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc44.x86_64.rpm` |
| Fedora 45 | `sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc45.x86_64.rpm` |
| Arch Linux | `sudo pacman -U ./windows-11-kde-theme-2.0.0-1-x86_64.pkg.tar.zst` |
| openSUSE Tumbleweed | `sudo zypper install ./windows-11-kde-theme-2.0.0-1.suse.x86_64.rpm` |
| Debian (forky / sid) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+debian_amd64.deb` |
| Ubuntu (rolling) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+ubuntu_amd64.deb` |
| KDE neon (User Edition) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+neon_amd64.deb` |

Für die normale Installation benötigst du das Hauptpaket `windows-11-kde-theme`. Dateien mit `-debug` oder `-dbgsym` enthalten Debug-Symbole und ersetzen das Hauptpaket nicht.

Die DEB-Dateien für Debian, Ubuntu und KDE neon sind nicht austauschbar, ebenso wenig die Fedora-44- und Fedora-45-RPMs. Fehlt ein passendes Paket, baue es anhand der [Installationsanleitung](REFERENCE.md) selbst oder nutze auf einem kompatiblen herkömmlichen System den Quellcode-Installer. Deaktiviere keine Abhängigkeitsprüfungen.

### NixOS

Unter NixOS ist Nix Profile oder eine deklarative Konfiguration erforderlich; der allgemeine Installer lehnt NixOS ab. Führe für ein Benutzerprofil die folgenden Befehle in Bash aus. Dadurch wird gegen die nixpkgs-Revision des laufenden Systems gebaut:

```bash
revision="$(nixos-version --json | sed -n 's/.*"nixpkgsRevision"[[:space:]]*:[[:space:]]*"\([0-9a-f]\{40\}\)".*/\1/p')"
test -n "$revision" && nix profile install \
  --override-input nixpkgs "github:NixOS/nixpkgs/$revision" \
  "github:YohakuSama/Windows-11-KDE-Theme/v2.0.0#windows-11-kde-theme"
```

Für eine deklarative Installation füge `github:YohakuSama/Windows-11-KDE-Theme/v2.0.0` als Flake-Eingabe hinzu und lass dessen nixpkgs-Eingabe der des Systems folgen. Importiere `nixosModules.windows-modern` oder in Home Manager `homeModules.windows-modern`. Im jeweiligen Modul:

```nix
windowsModern = {
  enable = true;
  flavor = "dark";
};
```

Baue das System bzw. Home Manager wie gewohnt neu. Ein NixOS-Systempaket oder Nix Profile muss anschließend für den Benutzer aktiviert werden. Von Home Manager verwaltete Einstellungen sollten nicht zusätzlich imperativ aktiviert werden. Nach einem NixOS-Update muss das Profil gegen die aktuelle nixpkgs-Revision neu gebaut werden. Weitere Optionen stehen in der [Anleitung](REFERENCE.md).

### Alternative: Installation aus dem Quellcode

Auf kompatiblen herkömmlichen Distributionen ohne geeignetes Paket kannst du den Installer aus dem Release-Tag verwenden. Er baut und installiert die Komponenten und wendet das Design an. Starte ihn als normaler Desktop-Benutzer; benötigte Administratorrechte werden gezielt angefordert.

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all --dark
```

Mit `--light` wählst du das helle Design. Bewahre das Quellverzeichnis für die Deinstallation auf. Bei einem Fehler in einer Komponente behebe dessen Ursache vor einem erneuten Versuch oder stelle die Sicherung wieder her. Eine teilweise Installation ist kein Erfolg. Diese Methode ist nicht für NixOS oder unveränderliche Systeme gedacht.

### 2. Design nach der Paketinstallation aktivieren

Führe im angemeldeten Plasma-Desktop einmal folgenden Befehl als normaler Benutzer aus, niemals mit sudo. Bei der ersten Aktivierung werden die ursprünglichen Einstellungen gesichert.

```bash
windows-11-kde-theme apply --dark
```

Nutze `--light` für die helle Variante. Ergänze `--no-layout-reset`, um die bisherigen Kontrollleisten zu behalten. Melde dich ab und wieder an, damit Plasma und KWin ihre nativen Erweiterungen laden. Der Quellcode-Installer wendet das Design bereits selbst an.

## Aktualisieren und im Alltag verwenden

Installiere bei nativen Paketen zuerst die neue passende Paketversion, danach aktualisiere die Benutzereinstellungen mit `upgrade`. Die ursprüngliche Sicherung bleibt erhalten. Alle folgenden Befehle ohne sudo ausführen:

| Befehl | Funktion |
| --- | --- |
| `windows-11-kde-theme upgrade` | Benutzereinstellungen nach dem Paketupdate abgleichen; Layout und Original-Sicherung behalten. |
| `windows-11-kde-theme mode light` / `windows-11-kde-theme mode dark` | Zwischen hellem und dunklem Design wechseln. |
| `windows-11-kde-theme transparency off` / `windows-11-kde-theme transparency on` | Mica-/Acrylic-Transparenz des Designs aus- bzw. einschalten. |
| `windows-11-kde-theme status` / `windows-11-kde-theme --version` | Version, Benutzerzustand und Plugin-Pfad anzeigen. |
| `windows-11-kde-theme deactivate` | Vorübergehend zu Breeze zurückkehren, Sicherung behalten. |
| `windows-11-kde-theme backups` | Gesicherte Konfigurationen auflisten. |

Auch bei den abgekürzten Unterbefehlen ist `windows-11-kde-theme` voranzustellen. Die Farbschemata stehen außerdem unter Systemeinstellungen → Farben zur Auswahl. Nach einem Plugin-Update ab- und wieder anmelden. Deklarative NixOS-Installationen verwenden `windowsModern.flavor` und `windowsModern.transparency.enable`; zum Update Flake-Eingabe aktualisieren und neu bauen. Skriptinstallationen über den entsprechenden Release-Installer aktualisieren, nicht durch Überinstallieren eines nativen Pakets.

## Fehlerbehebung

- **Paket fehlt oder Abhängigkeiten lassen sich nicht auflösen:** Distribution, Architektur, Plasma/KWin/Qt und Paketdatei prüfen. Nutze passende Paketquellen oder baue gegen den installierten Desktop. Keine Abhängigkeitsprüfung umgehen.
- **Nach der Installation sieht alles unverändert aus:** Mit `windows-11-kde-theme status` prüfen, als Desktop-Benutzer aktivieren und neu anmelden. Die Sitzung muss Wayland verwenden. Ein unverändertes Layout kann an `--no-layout-reset` liegen.
- **Fehlende Applets, Plugin-Ladefehler oder alte Optik nach einem Update:** Auf ABI-Konflikte und gemischte Altinstallationen prüfen. Passendes Paket installieren, `windows-11-kde-theme upgrade` ausführen und neu anmelden. Unter NixOS gegen die laufende Systemrevision bauen.
- **Schwarze oder fehlerhaft transparente Menüs:** Zunächst `windows-11-kde-theme transparency off` probieren. Falls nötig mit `deactivate` zu Breeze wechseln oder die ursprüngliche Konfiguration wiederherstellen. Nicht das gesamte KDE-Konfigurationsverzeichnis löschen.
- **Abgebrochene Skriptinstallation:** Fehlerhafte Komponente notieren, Quellcode und Sicherungen behalten. Nach Behebung erneut installieren oder mit dem zugehörigen Deinstallationsskript zurücksetzen.

Für einen Fehlerbericht sammle in der betroffenen Desktop-Sitzung diese Informationen (status ist für native Pakete gedacht):

```bash
cat /etc/os-release
uname -m
echo "$XDG_SESSION_TYPE"
plasmashell --version
kwin_wayland --version
windows-11-kde-theme status
journalctl --user -b -n 200 --no-pager
```

Melde den fehlgeschlagenen Befehl, die Fehlermeldung, Theme-Version, Distribution, Desktop-Versionen, GPU/Treiber, Auflösung und Skalierung, Schritte zur Reproduktion und einen Screenshot bzw. ein Protokoll in [GitHub Issues](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues). Entferne private Daten und Zugangsdaten. Wenn der Desktop nicht startet, behalte die Sicherungen und melde den Startfehler, statt `~/.config` zu löschen.

## Deinstallation und Wiederherstellung

Bei nativen Paketen und imperativen Nix-Profilen zuerst als Desktop-Benutzer die ursprüngliche Konfiguration wiederherstellen, solange das CLI noch installiert ist. Bei Bedarf die Sicherungen auflisten:

```bash
windows-11-kde-theme backups
windows-11-kde-theme restore
```

Erst nach erfolgreicher Wiederherstellung das Paket mit dem zutreffenden Befehl entfernen:

| Distribution | Befehl |
| --- | --- |
| Fedora | `sudo dnf remove windows-11-kde-theme` |
| Arch Linux | `sudo pacman -R windows-11-kde-theme` |
| openSUSE | `sudo zypper remove windows-11-kde-theme` |
| Debian / Ubuntu / KDE neon | `sudo apt purge windows-11-kde-theme` |
| Nix Profile | `nix profile remove windows-11-kde-theme` |

Bei Nix Profile mit `nix profile list` den tatsächlichen Eintragsnamen prüfen. Bei deklarativen Installationen das Modul in der Konfiguration deaktivieren oder entfernen und neu bauen. Wurde das Design imperativ aktiviert, vor dem Paketentfernen wiederherstellen. Home-Manager-Einstellungen in der deklarativen Konfiguration ändern.

Wurde das native Paket bereits entfernt, kann das bei der Aktivierung angelegte Wiederherstellungsskript helfen, sofern es vorhanden ist:

```bash
~/.local/share/windows-modern/recovery/restore-desktop.sh
```

Bei einer Installation über `install.sh` stattdessen im Quellverzeichnis derselben Version ausführen und die Frage zur Wiederherstellung beantworten:

```bash
bash uninstall.sh all
```

Falls die Sicherung zunächst beibehalten wurde oder eine andere Sicherung ausgewählt werden soll:

```bash
bash uninstall.sh --list-backups
bash uninstall.sh --restore
```

Das native CLI unterstützt nach `backups` auch `restore BACKUP_ID`. Melde dich nach der Wiederherstellung neu an. Lösche Sicherungen erst, wenn der ursprüngliche Desktop wieder funktioniert. Falls keine Sicherung vorhanden ist oder die Wiederherstellung fehlschlägt, behalte die Dateien und melde das Problem.

### Umstieg von früheren optionalen Komponenten

Wenn du den früheren gepatchten PLM-Greeter installiert hast, stelle das Originalpaket deiner Distribution anhand der [Wiederherstellungsanleitung](REFERENCE.md#legacy-component-recovery) wieder her. Entferne vor dem Umstieg in deiner Nix-Konfiguration `windowsModern.login.enable` und `windowsModern.boot.plymouth.enable` und stelle die ursprünglichen Plymouth-Einstellungen wieder her. Falls du das frühere Firefox-Stylesheet manuell installiert hast, stelle die Sicherung deiner `chrome/userChrome.css` wieder her oder entferne nur die damals hinzugefügten Regeln und starte Firefox neu. Die normale Aktivierung und Deinstallation verändert diese Systemkomponenten und Browserprofile nicht.

## Screenshots

| Hell | Dunkel |
| :---: | :---: |
| ![Desktop](../../docs/screenshots/desktop-light.png) | ![Desktop](../../docs/screenshots/desktop.png) |
| ![Startmenü](../../docs/screenshots/start-menu-light.png) | ![Startmenü](../../docs/screenshots/start-menu.png) |
| ![Suche](../../docs/screenshots/search-light.png) | ![Suche](../../docs/screenshots/search.png) |
| ![Schnelleinstellungen](../../docs/screenshots/quick-settings-light.png) | ![Schnelleinstellungen](../../docs/screenshots/quick-settings.png) |
| ![Benachrichtigungen und Kalender](../../docs/screenshots/notifications-calendar-light.png) | ![Benachrichtigungen und Kalender](../../docs/screenshots/notifications-calendar.png) |

Die Screenshots zeigen das Design; die Darstellung hängt von Compositor, Grafikkarte und Skalierung ab. Der [Vorbereitungsstand von 2.0.0](https://github.com/YohakuSama/Windows-11-KDE-Theme/actions/runs/48790357036) bestand die Repository-Prüfung und alle sieben nativen Paketbauten. Damit sind nicht sämtliche Laufzeitumgebungen oder NixOS/atomare Systeme validiert.

## Dokumentation und Community

- [Ausführliche Bau-, Installations- und Wiederherstellungsanleitung (Englisch)](REFERENCE.md)
- [Änderungsprotokoll](../../CHANGELOG.md)
- [Entwicklerdokumentation](../../docs/README.md)
- [Qualitätsprotokoll](../../docs/PROJECT_QUALITY_LEDGER.md)
- [Fehler melden](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues) · [Telegram](https://t.me/PretendWin11)

Fehlerberichte und Beiträge sind willkommen. Beachte vor Codeänderungen die [Entwicklungsrichtlinien](../../AGENTS.md) und das Qualitätsprotokoll.

## Lizenz und Danksagung

Der Theme-Code steht unter [GPL-3.0](../../LICENSE). Für Drittanbieterressourcen sowie Microsoft-Grafiken, Schriften und Klänge gelten deren eigene Bedingungen; siehe [ATTRIBUTION.md](../../ATTRIBUTION.md) und [Upstream-Hinweise](../UPSTREAM.md). Das unabhängige Projekt ist weder Microsoft noch KDE angegliedert.
