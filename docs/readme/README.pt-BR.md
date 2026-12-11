<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">A experiência de desktop do Windows 11 26H2 para KDE Plasma.</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases"><img src="https://img.shields.io/github/v/release/YohakuSama/Windows-11-KDE-Theme?color=0078D4&style=flat-square" alt="Latest release" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0" /></a>
  <a href="https://kde.org/plasma-desktop/"><img src="https://img.shields.io/badge/KDE%20Plasma-6.8-1D99F3?style=flat-square&logo=kde&logoColor=white" alt="KDE Plasma 6.8" /></a>
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/stargazers"><img src="https://img.shields.io/github/stars/YohakuSama/Windows-11-KDE-Theme?style=flat-square&logo=github" alt="GitHub Stars" /></a>
</p>

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Русский](README.ru.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · **Português (Brasil)** · [Italiano](README.it.md)

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/Entre%20no%20Telegram-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Entre no Telegram" /></a>
</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">Reportar um problema</a>
</p>

## Capturas de tela

| Claro | Escuro |
| :---: | :---: |
| ![Área de trabalho · Claro](../../docs/screenshots/desktop-light.png) | ![Área de trabalho · Escuro](../../docs/screenshots/desktop.png) |
| ![Menu Iniciar · Claro](../../docs/screenshots/start-menu-light.png) | ![Menu Iniciar · Escuro](../../docs/screenshots/start-menu.png) |
| ![Pesquisa · Claro](../../docs/screenshots/search-light.png) | ![Pesquisa · Escuro](../../docs/screenshots/search.png) |
| ![Configurações rápidas · Claro](../../docs/screenshots/quick-settings-light.png) | ![Configurações rápidas · Escuro](../../docs/screenshots/quick-settings.png) |
| ![Notificações · Claro](../../docs/screenshots/notifications-calendar-light.png) | ![Notificações · Escuro](../../docs/screenshots/notifications-calendar.png) |

## Recursos

- Menu Iniciar, pesquisa, barra de tarefas e bandeja do sistema
- Configurações rápidas, central de notificações e calendário
- Visão de tarefas, alternância de janelas, tela de bloqueio e menu de contexto da área de trabalho
- Materiais Mica e Acrylic, cantos arredondados e cor de destaque dinâmica
- Temas claro e escuro, ícones, cursores, fontes e sons do sistema
- 11 idiomas de interface

## Instalação

**Ambiente:** KDE Plasma 6.8 (KWin >= 6.6) · Wayland

NixOS · Arch Linux · Fedora (44+) · openSUSE Tumbleweed · Debian (`forky`/`sid`) · Ubuntu (26.10+) · KDE neon

### Pacotes nativos (`windows-11-kde-theme`)

Instale o pacote unificado `windows-11-kde-theme` (inclui os modos claro e escuro) a partir da [versão mais recente](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest) ou compile a partir do código-fonte:

- **NixOS:** [Nix Profile / Flake / instalador](REFERENCE.md#nixos)
- **Arch Linux:** [Compilação do pacote nativo](REFERENCE.md#arch-linux-aur--makepkg)
- **Fedora:** [RPM / DNF](REFERENCE.md#fedora-dnf--rpm)
- **openSUSE:** [RPM / Zypper](REFERENCE.md#opensuse-tumbleweed-zypper--rpm)
- **Debian / Ubuntu / KDE neon:** [DEB / APT](REFERENCE.md#debian-ubuntu--kde-neon-apt--deb)

Em seguida, ative o tema, alterne o modo ou restaure a configuração original do KDE como seu usuário normal (sem `sudo`):

```bash
windows-11-kde-theme apply --dark     # ou --light (faz backup da configuração original)
windows-11-kde-theme upgrade          # sincronizar após atualização do pacote
windows-11-kde-theme restore          # restaurar a área de trabalho KDE original
```

Alterne os modos em Configurações do sistema → Cores → Windows 11 Light / Windows 11 Dark. Ambos os modos estão incluídos no pacote completo. Os pacotes nativos ficam disponíveis para download quando os arquivos correspondentes são publicados na release.

### Instalador genérico (outras distribuições compatíveis)

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all                   # desinstalar: bash uninstall.sh all
```

[Guia completo de instalação, atualização, desinstalação e atalhos (EN)](REFERENCE.md)

## Documentação

[Documentação técnica (EN)](../../docs/README.md)

Licença do código do tema: [GPL-3.0](../../LICENSE) · [Avisos de direitos de terceiros](../../ATTRIBUTION.md)

[Registro de alterações](../../CHANGELOG.md)
