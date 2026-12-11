<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">Uma experiência de desktop inspirada no Windows 11 26H2, com os serviços nativos do KDE Plasma.</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases"><img src="https://img.shields.io/github/v/release/YohakuSama/Windows-11-KDE-Theme?color=0078D4&style=flat-square" alt="Latest release" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0" /></a>
  <a href="https://kde.org/plasma-desktop/"><img src="https://img.shields.io/badge/KDE%20Plasma-6.8-1D99F3?style=flat-square&logo=kde&logoColor=white" alt="KDE Plasma 6.8" /></a>
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/stargazers"><img src="https://img.shields.io/github/stars/YohakuSama/Windows-11-KDE-Theme?style=flat-square&logo=github" alt="GitHub Stars" /></a>
</p>

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Русский](README.ru.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · **Português (Brasil)** · [Italiano](README.it.md)

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest">Downloads</a> ·
  <a href="#instalação">Instalação</a> ·
  <a href="#solução-de-problemas">Solução de problemas</a> ·
  <a href="../../CHANGELOG.md">Histórico de alterações</a> ·
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">Relatar um problema</a>
</p>

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/Telegram-Entre%20no%20grupo%20do%20-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Entre no grupo do Telegram" /></a>
</p>

![Área de trabalho](../../docs/screenshots/desktop.png)

O Windows 11 Theme for KDE Plasma reúne componentes da área de trabalho, extensões nativas e recursos visuais. O Plasma, o KWin e os serviços do KDE continuam responsáveis pelas funções do sistema. A versão 2.0.0 unifica o empacotamento para várias distribuições. Os modos claro e escuro fazem parte do mesmo pacote.

## O que está incluído

- **Menu Iniciar e pesquisa:** aplicativos fixados, recomendações, lista de aplicativos, busca por arquivos e aplicativos, menus de conta e energia e ações de contexto.
- **Barra de tarefas:** aplicativos fixados e em execução, grupos de janelas, prévias, indicadores de progresso e badges, controles de mídia, listas de atalhos, visão de tarefas e mostrar área de trabalho.
- **Bandeja do sistema e configurações rápidas:** ícones ocultos, Wi-Fi, Bluetooth, volume, microfone, brilho, bateria, mídia, métodos de entrada e dispositivos removíveis, com os serviços nativos do KDE.
- **Notificações e calendário:** avisos na área de trabalho, histórico e ações, indicador de notificações, calendário, fusos horários, Não perturbe e sessões de foco.
- **Ferramentas da área de trabalho:** histórico da área de transferência, seletor de emojis, caixa Executar e menu de contexto.
- **Gerenciamento de janelas:** Alt+Tab, layouts de encaixe (Snap Layouts), atalhos de encaixe, decorações, cantos arredondados, sombras e indicadores de volume e brilho (OSD).
- **Aparência:** estilos coordenados de Plasma e Qt/Kvantum, esquemas claro e escuro, cor de destaque baseada no papel de parede, materiais inspirados em Mica e Acrylic, símbolos do sistema, papéis de parede, cursores, fontes e sons. Os ícones próprios dos aplicativos e das Configurações do Sistema são preservados; alguns botões da barra de título GTK recebem ajustes pontuais.
- **Sessão:** tela de bloqueio nativa do KDE e animação de boas-vindas KSplash após a autenticação. O gerenciador de login, a animação de inicialização e os perfis do navegador permanecem intactos.
- **Integração:** atalhos no estilo Windows e serviços nativos do KDE para abertura de aplicativos, rede, mídia, notificações e dispositivos. Interface em 11 idiomas.

Alguns ajustes do Dolphin e do Konsole são adaptados ao tema, preservando as funções nativas desses aplicativos.

## Atalhos de teclado

Os atalhos são configurados quando os componentes correspondentes estão disponíveis. Conflitos com atalhos existentes ou ausência de aplicativos KDE podem impedir o registro.

| Atalho | Ação |
| --- | --- |
| `Win (Meta)` | Menu Iniciar |
| `Win + S` | Pesquisa |
| `Win + A` | Configurações rápidas |
| `Win + N` | Notificações e calendário |
| `Win + V` | Área de transferência e emojis |
| `Win + R` | Executar |
| `Win + L` | Bloquear sessão |
| `Win + Tab / Alt + Tab` | Visão de tarefas / alternar janelas |
| `Win + Z` | Snap Layouts |
| `Win + X` | Menu de links rápidos |
| `Win + Up / Down` | Encaixar, maximizar, restaurar ou minimizar |
| `Win + D / Win + M` | Mostrar área de trabalho / minimizar todas as janelas |
| `Ctrl + Shift + Esc` | Monitor do sistema |
| `PrtSc / Win + Shift + S` | Captura de região (Spectacle) |

## Requisitos

O ambiente-alvo é KDE Plasma 6.8 em Wayland. As extensões nativas possuem caminhos de compatibilidade com KWin 6.6 a 6.8, mas a ABI precisa corresponder às versões instaladas de Plasma, KWin e Qt. Escolha um pacote para sua distribuição e arquitetura. Os sete builds da CI usam distribuições x86_64 convencionais e não validam todos os sistemas derivados, GPUs ou sistemas imutáveis. X11 não é o alvo. Não aplique os comandos DNF convencionais ao Fedora Kinoite ou a outros sistemas atômicos; a instalação via rpm-ostree não foi validada.

## Instalação

Dê preferência ao pacote nativo. O tema contém extensões compiladas de Plasma e KWin, além dos recursos gráficos. O gerenciador de pacotes cuida dos arquivos do sistema, dependências, atualização e remoção. O comando `windows-11-kde-theme` gerencia separadamente as configurações do usuário e suas cópias de segurança. Depois de instalar o pacote, ainda é necessário ativar o tema. Não misture a instalação por pacote com o script genérico.

Para migrar de uma instalação antiga por script, restaure primeiro o desktop e remova o tema com o desinstalador daquela versão; depois instale o pacote nativo. Não execute o desinstalador antigo sobre um pacote nativo ativo.

### 1. Instalar o pacote nativo

Na [versão mais recente](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest), baixe o pacote correspondente ao seu sistema e o arquivo `SHA256SUMS`. Abra um terminal na pasta de download e verifique o arquivo:

```bash
sha256sum --ignore-missing -c SHA256SUMS
```

Confirme que o pacote baixado aparece como OK. Se a soma não corresponder, baixe novamente. Os nomes abaixo são exemplos da versão 2.0.0; use o nome real do arquivo publicado caso seja diferente. Execute apenas o comando da sua distribuição.

| Distribuição | Comando |
| --- | --- |
| Fedora 44 | `sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc44.x86_64.rpm` |
| Fedora 45 | `sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc45.x86_64.rpm` |
| Arch Linux | `sudo pacman -U ./windows-11-kde-theme-2.0.0-1-x86_64.pkg.tar.zst` |
| openSUSE Tumbleweed | `sudo zypper install ./windows-11-kde-theme-2.0.0-1.suse.x86_64.rpm` |
| Debian (forky / sid) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+debian_amd64.deb` |
| Ubuntu (rolling) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+ubuntu_amd64.deb` |
| KDE neon (User Edition) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+neon_amd64.deb` |

Para uma instalação comum, escolha o pacote principal `windows-11-kde-theme`. Arquivos `-debug` e `-dbgsym` contêm símbolos de depuração e não substituem o pacote principal.

Os DEB de Debian, Ubuntu e KDE neon são distintos, assim como os RPM do Fedora 44 e 45. Se não houver um pacote compatível, compile-o seguindo o [guia detalhado](REFERENCE.md) ou use o instalador por código-fonte em uma distribuição convencional compatível. Não ignore as verificações de dependências.

### NixOS

No NixOS, use Nix Profile ou um módulo declarativo. O script genérico não permite a instalação nessa distribuição. Para instalar em um perfil de usuário, execute o seguinte no Bash: as extensões serão construídas com a revisão do nixpkgs do sistema em execução.

```bash
revision="$(nixos-version --json | sed -n 's/.*"nixpkgsRevision"[[:space:]]*:[[:space:]]*"\([0-9a-f]\{40\}\)".*/\1/p')"
test -n "$revision" && nix profile install \
  --override-input nixpkgs "github:NixOS/nixpkgs/$revision" \
  "github:YohakuSama/Windows-11-KDE-Theme/v2.0.0#windows-11-kde-theme"
```

Para uma instalação declarativa, adicione `github:YohakuSama/Windows-11-KDE-Theme/v2.0.0` às entradas do seu flake, faça a entrada nixpkgs acompanhar a do sistema e importe `nixosModules.windows-modern` (ou `homeModules.windows-modern` no Home Manager). No módulo apropriado:

```nix
windowsModern = {
  enable = true;
  flavor = "dark";
};
```

Reconstrua o NixOS ou Home Manager pelo fluxo habitual. O pacote de sistema NixOS e o Nix Profile exigem ativação pelo usuário. Não sobreponha uma ativação imperativa às configurações gerenciadas pelo Home Manager. Após atualizar o NixOS, reconstrua o perfil com a nova revisão do nixpkgs. Consulte o [guia](REFERENCE.md) para outras opções.

### Alternativa: instalação pelo código-fonte

Em uma distribuição convencional compatível sem pacote apropriado, use o código da tag estável. O script compila, instala e aplica o tema. Execute-o com sua conta normal, sem sudo; as operações no sistema pedirão privilégios quando necessário.

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all --dark
```

Use `--light` para o modo claro. Guarde o diretório do código-fonte para desinstalar. Se algum componente falhar, corrija o erro antes de tentar novamente ou siga o procedimento de recuperação. Uma instalação parcial não está concluída. Esta opção não se aplica ao NixOS nem a sistemas imutáveis.

### 2. Ativar o tema após instalar o pacote

Em uma sessão Plasma já iniciada, execute este comando uma vez como usuário normal, sem sudo. Na primeira ativação, será criada uma cópia das configurações originais.

```bash
windows-11-kde-theme apply --dark
```

Para o modo claro, use `--light`. Acrescente `--no-layout-reset` para manter seus painéis atuais. Encerre a sessão e entre novamente para carregar as extensões nativas de Plasma e KWin. O instalador pelo código-fonte já aplica o tema.

## Atualização e uso cotidiano

Na instalação por pacote, primeiro instale a nova versão compatível pelo gerenciador de pacotes. Depois sincronize as configurações do usuário com `upgrade`, preservando a cópia original. Execute os comandos abaixo sem sudo:

| Comando | Função |
| --- | --- |
| `windows-11-kde-theme upgrade` | Sincronizar configurações após atualizar o pacote, preservando o layout e a cópia original. |
| `windows-11-kde-theme mode light` / `windows-11-kde-theme mode dark` | Alternar entre os modos claro e escuro. |
| `windows-11-kde-theme transparency off` / `windows-11-kde-theme transparency on` | Desativar ou reativar a transparência Mica/Acrylic do tema. |
| `windows-11-kde-theme status` / `windows-11-kde-theme --version` | Consultar versão instalada, estado do usuário e caminho das extensões. |
| `windows-11-kde-theme deactivate` | Voltar temporariamente ao Breeze, mantendo a cópia de segurança. |
| `windows-11-kde-theme backups` | Listar as cópias de configuração. |

Os subcomandos abreviados também usam o prefixo `windows-11-kde-theme`. É possível selecionar Windows 11 Light/Dark em Configurações do Sistema → Cores. Após atualizar extensões nativas, encerre a sessão e entre novamente. No NixOS declarativo use `windowsModern.flavor` e `windowsModern.transparency.enable`; atualize a entrada do flake e reconstrua. Para instalações por script, siga o procedimento da versão desejada sem sobrepor um pacote nativo.

## Solução de problemas

- **Pacote ausente ou erro de dependências:** confira a distribuição, arquitetura, versões do Plasma/KWin/Qt e o arquivo escolhido. Use os repositórios correspondentes ou compile para o desktop instalado. Não force a instalação ignorando dependências.
- **A aparência não mudou:** consulte `windows-11-kde-theme status`, ative o tema com seu usuário e entre novamente na sessão. Confirme que está no Wayland. Se apenas o layout for diferente, verifique a opção `--no-layout-reset`.
- **Componentes ausentes, extensões que não carregam ou aparência antiga:** confira a compatibilidade da ABI e se houve mistura com uma instalação antiga por script. Instale o pacote compatível, execute `windows-11-kde-theme upgrade` e entre novamente na sessão. No NixOS, reconstrua com o nixpkgs atual.
- **Menus pretos, transparência ou renderização incorreta:** tente `windows-11-kde-theme transparency off`. Se necessário, use `deactivate` ou restaure a configuração original. Não apague todo o diretório de configurações do KDE.
- **Instalação por script interrompida:** anote o componente que falhou e mantenha o código-fonte e as cópias. Corrija a causa e tente novamente ou use o desinstalador da mesma versão.

Para relatar um problema, colete os seguintes dados na sessão afetada (status se aplica à instalação por pacote nativo):

```bash
cat /etc/os-release
uname -m
echo "$XDG_SESSION_TYPE"
plasmashell --version
kwin_wayland --version
windows-11-kde-theme status
journalctl --user -b -n 200 --no-pager
```

Em [GitHub Issues](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues), inclua o comando que falhou e o erro, versão do tema, distribuição, versões do desktop, GPU e driver, resolução e escala, passos para reproduzir e captura de tela ou log. Remova dados pessoais e credenciais. Se não conseguir entrar no desktop, preserve as cópias e relate a falha de inicialização; não apague `~/.config`.

## Desinstalar e recuperar a área de trabalho

Para pacotes nativos e Nix Profile imperativo, primeiro restaure as configurações originais com sua conta normal enquanto a CLI ainda estiver instalada. Liste as cópias se precisar escolher uma:

```bash
windows-11-kde-theme backups
windows-11-kde-theme restore
```

Após a restauração bem-sucedida, remova apenas o pacote correspondente ao seu método de instalação:

| Distribuição | Comando |
| --- | --- |
| Fedora | `sudo dnf remove windows-11-kde-theme` |
| Arch Linux | `sudo pacman -R windows-11-kde-theme` |
| openSUSE | `sudo zypper remove windows-11-kde-theme` |
| Debian / Ubuntu / KDE neon | `sudo apt purge windows-11-kde-theme` |
| Nix Profile | `nix profile remove windows-11-kde-theme` |

No Nix Profile, confira o nome real da entrada com `nix profile list`. Em instalações declarativas, desative ou remova o módulo e reconstrua. Se houve ativação pela CLI, restaure antes de remover o pacote. Altere as configurações gerenciadas pelo Home Manager na configuração declarativa.

Se o pacote nativo já foi removido, tente executar o script de recuperação criado durante a ativação, caso exista:

```bash
~/.local/share/windows-modern/recovery/restore-desktop.sh
```

Se a instalação foi feita com `install.sh`, use o desinstalador da mesma versão a partir da pasta do código-fonte e siga a solicitação de restauração:

```bash
bash uninstall.sh all
```

Caso tenha mantido a cópia de segurança ou precise selecionar outro snapshot:

```bash
bash uninstall.sh --list-backups
bash uninstall.sh --restore
```

A CLI nativa também aceita `restore BACKUP_ID` após a listagem com `backups`. Encerre a sessão e entre novamente após restaurar. Guarde as cópias até confirmar que o desktop original voltou a funcionar. Se a recuperação falhar ou não houver cópia, preserve os arquivos e relate o problema.

### Migração de componentes opcionais antigos

Se você instalou o antigo PLM modificado, restaure o pacote original da distribuição seguindo o [guia de recuperação](REFERENCE.md#legacy-component-recovery). Antes de migrar para este código, remova `windowsModern.login.enable` e `windowsModern.boot.plymouth.enable` da configuração Nix e restaure as configurações originais do Plymouth. Se adicionou manualmente a folha de estilos antiga do Firefox, restaure sua cópia de `chrome/userChrome.css` ou remova apenas as regras acrescentadas e reinicie o Firefox. A ativação e a desinstalação normais não alteram esses componentes nem os perfis do navegador.

## Capturas de tela

| Claro | Escuro |
| :---: | :---: |
| ![Área de trabalho](../../docs/screenshots/desktop-light.png) | ![Área de trabalho](../../docs/screenshots/desktop.png) |
| ![Menu Iniciar](../../docs/screenshots/start-menu-light.png) | ![Menu Iniciar](../../docs/screenshots/start-menu.png) |
| ![Pesquisa](../../docs/screenshots/search-light.png) | ![Pesquisa](../../docs/screenshots/search.png) |
| ![Configurações rápidas](../../docs/screenshots/quick-settings-light.png) | ![Configurações rápidas](../../docs/screenshots/quick-settings.png) |
| ![Notificações e calendário](../../docs/screenshots/notifications-calendar-light.png) | ![Notificações e calendário](../../docs/screenshots/notifications-calendar.png) |

As imagens mostram o design; a renderização depende do compositor, GPU e escala. A [base de preparação da versão 2.0.0](https://github.com/YohakuSama/Windows-11-KDE-Theme/actions/runs/48790357036) passou na verificação do repositório e nos sete builds de pacotes nativos. Isso não comprova o funcionamento em todos os ambientes, no NixOS ou em sistemas atômicos.

## Documentação e comunidade

- [Guia detalhado de compilação, instalação e recuperação (em inglês)](REFERENCE.md)
- [Histórico de alterações](../../CHANGELOG.md)
- [Documentação de desenvolvimento](../../docs/README.md)
- [Registro de qualidade](../../docs/PROJECT_QUALITY_LEDGER.md)
- [Relatar um problema](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues) · [Telegram](https://t.me/PretendWin11)

Contribuições e relatos reproduzíveis são bem-vindos. Antes de alterar o código, consulte as [diretrizes de desenvolvimento](../../AGENTS.md) e o registro de qualidade.

## Licença e créditos

O código do tema é distribuído sob a [GPL-3.0](../../LICENSE). Recursos de terceiros e imagens, fontes e sons da Microsoft mantêm suas próprias condições; consulte [ATTRIBUTION.md](../../ATTRIBUTION.md) e os [avisos de origem](../UPSTREAM.md). Este é um projeto independente, sem vínculo oficial com a Microsoft ou o KDE.
