<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">Un'esperienza desktop ispirata a Windows 11 26H2, basata sui servizi nativi di KDE Plasma.</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases"><img src="https://img.shields.io/github/v/release/YohakuSama/Windows-11-KDE-Theme?color=0078D4&style=flat-square" alt="Latest release" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0" /></a>
  <a href="https://kde.org/plasma-desktop/"><img src="https://img.shields.io/badge/KDE%20Plasma-6.8-1D99F3?style=flat-square&logo=kde&logoColor=white" alt="KDE Plasma 6.8" /></a>
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/stargazers"><img src="https://img.shields.io/github/stars/YohakuSama/Windows-11-KDE-Theme?style=flat-square&logo=github" alt="GitHub Stars" /></a>
</p>

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Русский](README.ru.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Português (Brasil)](README.pt-BR.md) · **Italiano**

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest">Download</a> ·
  <a href="#installazione">Installazione</a> ·
  <a href="#risoluzione-dei-problemi">Risoluzione dei problemi</a> ·
  <a href="../../CHANGELOG.md">Registro delle modifiche</a> ·
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">Segnala un problema</a>
</p>

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/Telegram-Unisciti%20al%20gruppo%20-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Unisciti al gruppo Telegram" /></a>
</p>

![Desktop](../../docs/screenshots/desktop.png)

Windows 11 Theme for KDE Plasma riunisce componenti del desktop, estensioni native e risorse grafiche. Le applicazioni e i servizi di KDE e KWin continuano a svolgere le loro funzioni. La versione 2.0.0 uniforma la creazione e la distribuzione dei pacchetti per più distribuzioni. Un unico pacchetto comprende entrambe le modalità, chiara e scura.

## Funzionalità incluse

- **Menu Start e ricerca:** applicazioni aggiunte, suggerimenti, elenco delle applicazioni, ricerca di file e app, menu account e alimentazione, azioni contestuali.
- **Barra delle applicazioni:** app aggiunte e in esecuzione, gruppi di finestre, anteprime, indicatori di avanzamento e badge, controlli multimediali, jump list, visualizzazione attività e mostra desktop.
- **Vassoio di sistema e impostazioni rapide:** icone nascoste, Wi-Fi, Bluetooth, volume, microfono, luminosità, batteria, media, metodi di input e dispositivi rimovibili tramite i servizi KDE.
- **Notifiche e calendario:** notifiche sul desktop, cronologia e azioni, indicatore delle notifiche, calendario, fusi orari, modalità Non disturbare e sessioni di concentrazione.
- **Strumenti del desktop:** cronologia degli appunti, selettore di emoji, finestra Esegui e menu contestuale del desktop.
- **Gestione delle finestre:** Alt+Tab, layout di affiancamento (Snap Layouts), scorciatoie per le finestre, decorazioni, angoli arrotondati, ombre e indicatori di volume e luminosità (OSD).
- **Aspetto:** stili coordinati Plasma e Qt/Kvantum, schemi chiari e scuri, colore d'accento basato sullo sfondo, materiali ispirati a Mica e Acrylic, simboli di sistema, sfondi, cursori, caratteri e suoni. Vengono mantenute le icone proprie delle applicazioni e delle impostazioni KDE; alcuni pulsanti della barra del titolo GTK ricevono ritocchi circoscritti.
- **Sessione:** schermata di blocco nativa di KDE e animazione di benvenuto KSplash dopo l'autenticazione. Il gestore di accesso, l'animazione di avvio e i profili del browser restano invariati.
- **Integrazione:** scorciatoie in stile Windows, avvio delle app e servizi KDE di rete, media, notifiche e dispositivi. Interfaccia in 11 lingue.

Alcune impostazioni di Dolphin e Konsole sono adattate al tema, mentre le funzionalità native delle applicazioni restano invariate.

## Scorciatoie da tastiera

Le scorciatoie vengono configurate quando sono disponibili i componenti corrispondenti. Associazioni già occupate o applicazioni KDE mancanti possono impedirne la registrazione.

| Scorciatoia | Azione |
| --- | --- |
| `Win (Meta)` | Menu Start |
| `Win + S` | Ricerca |
| `Win + A` | Impostazioni rapide |
| `Win + N` | Notifiche e calendario |
| `Win + V` | Appunti ed emoji |
| `Win + R` | Esegui |
| `Win + L` | Blocco schermo |
| `Win + Tab / Alt + Tab` | Vista attività / cambio finestra |
| `Win + Z` | Snap Layouts |
| `Win + X` | Menu collegamenti rapidi |
| `Win + Up / Down` | Affiancare, massimizzare, ripristinare o minimizzare |
| `Win + D / Win + M` | Mostrare il desktop / minimizzare tutte le finestre |
| `Ctrl + Shift + Esc` | Monitor di sistema |
| `PrtSc / Win + Shift + S` | Cattura area (Spectacle) |

## Requisiti

L'ambiente di riferimento è KDE Plasma 6.8 su Wayland. Le estensioni native prevedono percorsi di compatibilità con KWin 6.6–6.8, ma l'ABI deve corrispondere alle versioni installate di Plasma, KWin e Qt. Scegli il pacchetto per la tua distribuzione e architettura. Le sette compilazioni CI riguardano distribuzioni x86_64 tradizionali; non convalidano tutte le derivate, GPU o distribuzioni immutabili. X11 non è l'ambiente di riferimento. Fedora Kinoite e gli altri sistemi atomici non seguono i normali comandi DNF riportati sotto; l'installazione con rpm-ostree non è stata convalidata.

## Installazione

È consigliato il pacchetto nativo. Il tema comprende estensioni Plasma/KWin compilate, non soltanto risorse grafiche. Il gestore pacchetti amministra file di sistema, dipendenze, aggiornamenti e rimozione. Il comando `windows-11-kde-theme` gestisce separatamente le impostazioni dell'utente e le copie di sicurezza. Dopo aver installato il pacchetto occorre attivare il tema. Non sovrapporre l'installazione tramite pacchetto a quella tramite script generico.

Per passare da una vecchia installazione tramite script al pacchetto nativo, ripristina prima il desktop e rimuovi il tema con lo script di disinstallazione della vecchia versione. Installa poi il pacchetto; non eseguire il vecchio disinstallatore su un pacchetto nativo attivo.

### 1. Installare il pacchetto nativo

Dall'[ultima versione pubblicata](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest), scarica il pacchetto adatto al tuo sistema e `SHA256SUMS`. Apri un terminale nella cartella dei download e verifica il file:

```bash
sha256sum --ignore-missing -c SHA256SUMS
```

Assicurati che il pacchetto scelto risulti OK. Se la somma di controllo non corrisponde, scaricalo di nuovo. I nomi qui sotto sono esempi della versione 2.0.0: usa il nome esatto del file pubblicato se diverso. Esegui soltanto il comando relativo alla tua distribuzione.

| Distribuzione | Comando |
| --- | --- |
| Fedora 44 | `sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc44.x86_64.rpm` |
| Fedora 45 | `sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc45.x86_64.rpm` |
| Arch Linux | `sudo pacman -U ./windows-11-kde-theme-2.0.0-1-x86_64.pkg.tar.zst` |
| openSUSE Tumbleweed | `sudo zypper install ./windows-11-kde-theme-2.0.0-1.suse.x86_64.rpm` |
| Debian (forky / sid) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+debian_amd64.deb` |
| Ubuntu (rolling) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+ubuntu_amd64.deb` |
| KDE neon (User Edition) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+neon_amd64.deb` |

Per l'installazione normale, scegli il pacchetto principale `windows-11-kde-theme`. I file `-debug` e `-dbgsym` contengono simboli di debug e non sostituiscono il pacchetto principale.

I DEB di Debian, Ubuntu e KDE neon non sono intercambiabili, come gli RPM di Fedora 44 e 45. Se manca un pacchetto compatibile, compilalo seguendo la [guida dettagliata](REFERENCE.md) oppure usa lo script sorgente su una distribuzione tradizionale compatibile. Non saltare i controlli delle dipendenze.

### NixOS

Su NixOS usa Nix Profile o un modulo dichiarativo: lo script generico rifiuta l'installazione su NixOS. Per un profilo utente esegui in Bash i comandi seguenti, in modo da compilare le estensioni con la revisione nixpkgs del sistema in esecuzione:

```bash
revision="$(nixos-version --json | sed -n 's/.*"nixpkgsRevision"[[:space:]]*:[[:space:]]*"\([0-9a-f]\{40\}\)".*/\1/p')"
test -n "$revision" && nix profile install \
  --override-input nixpkgs "github:NixOS/nixpkgs/$revision" \
  "github:YohakuSama/Windows-11-KDE-Theme/v2.0.0#windows-11-kde-theme"
```

Per una configurazione dichiarativa, aggiungi `github:YohakuSama/Windows-11-KDE-Theme/v2.0.0` agli input del tuo flake e fai seguire al suo input nixpkgs quello del sistema. Importa `nixosModules.windows-modern` (oppure `homeModules.windows-modern` con Home Manager). Nel modulo appropriato:

```nix
windowsModern = {
  enable = true;
  flavor = "dark";
};
```

Ricostruisci NixOS o Home Manager con il tuo flusso abituale. Il pacchetto di sistema NixOS e Nix Profile richiedono l'attivazione utente; non applicare un'attivazione imperativa alle impostazioni gestite da Home Manager. Dopo un aggiornamento di NixOS ricostruisci il profilo con la nuova revisione nixpkgs. Per altre opzioni consulta la [guida](REFERENCE.md).

### Alternativa: installare dal codice sorgente

Su una distribuzione tradizionale compatibile senza un pacchetto adatto, usa i sorgenti del tag stabile. Lo script compila, installa e applica il tema. Avvialo dal tuo account desktop, senza sudo; chiederà i privilegi necessari per i componenti di sistema.

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all --dark
```

Usa `--light` per la modalità chiara. Conserva la cartella dei sorgenti per la disinstallazione. Se un componente non viene installato, risolvi l'errore prima di riprovare oppure segui la procedura di ripristino. Un'installazione parziale non è conclusa. Non usare questa procedura su NixOS o su sistemi immutabili.

### 2. Attivare il tema dopo l'installazione del pacchetto

In una sessione Plasma già aperta, esegui una volta questo comando come utente normale, senza sudo. Alla prima attivazione viene salvata la configurazione originale.

```bash
windows-11-kde-theme apply --dark
```

Per la modalità chiara usa `--light`. Aggiungi `--no-layout-reset` per mantenere i pannelli esistenti. Esci dalla sessione e accedi di nuovo per caricare le estensioni native di Plasma e KWin. Lo script sorgente applica già il tema.

## Aggiornamenti e utilizzo quotidiano

Con i pacchetti nativi, installa prima la nuova versione compatibile tramite il gestore pacchetti, poi sincronizza le impostazioni dell'utente con `upgrade`. Il backup originale viene mantenuto. Esegui i comandi seguenti senza sudo:

| Comando | Funzione |
| --- | --- |
| `windows-11-kde-theme upgrade` | Sincronizzare le impostazioni dopo l'aggiornamento, conservando disposizione e backup originale. |
| `windows-11-kde-theme mode light` / `windows-11-kde-theme mode dark` | Passare dalla modalità chiara a quella scura e viceversa. |
| `windows-11-kde-theme transparency off` / `windows-11-kde-theme transparency on` | Disattivare o riattivare la trasparenza Mica/Acrylic del tema. |
| `windows-11-kde-theme status` / `windows-11-kde-theme --version` | Mostrare versione, stato utente e percorso delle estensioni. |
| `windows-11-kde-theme deactivate` | Tornare temporaneamente a Breeze mantenendo il backup. |
| `windows-11-kde-theme backups` | Elencare le copie di configurazione. |

Anteponi `windows-11-kde-theme` anche ai sottocomandi abbreviati. Puoi scegliere Windows 11 Light/Dark in Impostazioni di sistema → Colori. Dopo aver aggiornato le estensioni native, esci e accedi nuovamente. Su NixOS dichiarativo usa `windowsModern.flavor` e `windowsModern.transparency.enable`; aggiorna l'input del flake e ricostruisci. Per un'installazione tramite script, segui la procedura della versione desiderata senza sovrapporre un pacchetto nativo.

## Risoluzione dei problemi

- **Pacchetto assente o errore di dipendenze:** controlla distribuzione, architettura, Plasma/KWin/Qt e il file scelto. Usa i repository appropriati o compila per il desktop installato. Non forzare l'installazione ignorando le dipendenze.
- **L'aspetto è rimasto invariato:** controlla `windows-11-kde-theme status`, attiva il tema come utente desktop e accedi di nuovo. Verifica la sessione Wayland. Se cambia soltanto la disposizione dei pannelli, controlla `--no-layout-reset`.
- **Componenti mancanti, estensioni che non si caricano o vecchio aspetto dopo un aggiornamento:** verifica la compatibilità ABI e le installazioni precedenti sovrapposte. Installa il pacchetto compatibile, esegui `windows-11-kde-theme upgrade` e accedi di nuovo. Su NixOS ricompila con il nixpkgs del sistema.
- **Menu neri, trasparenza errata o problemi di rendering:** prova `windows-11-kde-theme transparency off`. Se necessario, usa `deactivate` o ripristina il desktop originale. Non cancellare l'intera configurazione KDE.
- **Script interrotto:** annota il componente che ha dato errore e conserva sorgenti e backup. Risolvi la causa prima di riprovare o usa lo script di disinstallazione della stessa versione.

Per segnalare un problema raccogli queste informazioni nella sessione interessata (status è previsto per i pacchetti nativi):

```bash
cat /etc/os-release
uname -m
echo "$XDG_SESSION_TYPE"
plasmashell --version
kwin_wayland --version
windows-11-kde-theme status
journalctl --user -b -n 200 --no-pager
```

Su [GitHub Issues](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues) indica comando ed errore, versione del tema, distribuzione, versioni del desktop, GPU e driver, risoluzione e scala, passaggi per riprodurre il problema e schermate o log. Rimuovi dati personali e credenziali. Se il desktop non si avvia, conserva le copie e segnala l'errore di avvio; non cancellare `~/.config`.

## Disinstallare e ripristinare il desktop

Per pacchetti nativi e Nix Profile imperativo, ripristina prima la configurazione originale come utente desktop, mentre la CLI è ancora installata. Se necessario elenca le copie di sicurezza:

```bash
windows-11-kde-theme backups
windows-11-kde-theme restore
```

Solo dopo il ripristino riuscito, rimuovi il pacchetto con il comando corrispondente alla tua installazione:

| Distribuzione | Comando |
| --- | --- |
| Fedora | `sudo dnf remove windows-11-kde-theme` |
| Arch Linux | `sudo pacman -R windows-11-kde-theme` |
| openSUSE | `sudo zypper remove windows-11-kde-theme` |
| Debian / Ubuntu / KDE neon | `sudo apt purge windows-11-kde-theme` |
| Nix Profile | `nix profile remove windows-11-kde-theme` |

Per Nix Profile verifica il nome reale della voce con `nix profile list`. Con una configurazione dichiarativa, disattiva o rimuovi il modulo e ricostruisci. Se hai attivato il tema tramite CLI, ripristina prima di rimuovere il pacchetto. Modifica le impostazioni gestite da Home Manager nella sua configurazione.

Se hai già rimosso il pacchetto nativo, prova a eseguire lo script di ripristino salvato durante l'attivazione, se presente:

```bash
~/.local/share/windows-modern/recovery/restore-desktop.sh
```

Se hai installato con `install.sh`, esegui lo script di disinstallazione della stessa versione dalla cartella dei sorgenti e segui la richiesta di ripristino:

```bash
bash uninstall.sh all
```

Se hai conservato il backup o devi selezionare un'altra copia:

```bash
bash uninstall.sh --list-backups
bash uninstall.sh --restore
```

La CLI nativa accetta anche `restore BACKUP_ID` dopo `backups`. Esci dalla sessione e accedi di nuovo dopo il ripristino. Conserva i backup finché il desktop originale non funziona correttamente. Se il ripristino fallisce o non c'è alcuna copia, conserva i file e segnala il problema.

### Migrazione dai vecchi componenti facoltativi

Se avevi installato il vecchio greeter PLM modificato, ripristina il pacchetto originale della distribuzione seguendo la [procedura di recupero](REFERENCE.md#legacy-component-recovery). Prima di passare a questi sorgenti, rimuovi `windowsModern.login.enable` e `windowsModern.boot.plymouth.enable` dalla configurazione Nix e ripristina le impostazioni Plymouth originali. Se avevi aggiunto manualmente il vecchio foglio di stile Firefox, ripristina il backup di `chrome/userChrome.css` o rimuovi solo le regole aggiunte, quindi riavvia Firefox. L'attivazione e la disinstallazione normali del tema non modificano questi componenti né i profili del browser.

## Schermate

| Chiaro | Scuro |
| :---: | :---: |
| ![Desktop](../../docs/screenshots/desktop-light.png) | ![Desktop](../../docs/screenshots/desktop.png) |
| ![Menu Start](../../docs/screenshots/start-menu-light.png) | ![Menu Start](../../docs/screenshots/start-menu.png) |
| ![Ricerca](../../docs/screenshots/search-light.png) | ![Ricerca](../../docs/screenshots/search.png) |
| ![Impostazioni rapide](../../docs/screenshots/quick-settings-light.png) | ![Impostazioni rapide](../../docs/screenshots/quick-settings.png) |
| ![Notifiche e calendario](../../docs/screenshots/notifications-calendar-light.png) | ![Notifiche e calendario](../../docs/screenshots/notifications-calendar.png) |

Le schermate mostrano il design; il risultato dipende dal compositore, GPU e scala. La [base di preparazione della versione 2.0.0](https://github.com/YohakuSama/Windows-11-KDE-Theme/actions/runs/48790357036) ha superato la verifica del repository e le sette compilazioni dei pacchetti nativi. Questi risultati non convalidano tutti gli ambienti reali, NixOS o i sistemi atomici.

## Documentazione e comunità

- [Guida dettagliata alla compilazione, installazione e ripristino (inglese)](REFERENCE.md)
- [Registro delle modifiche](../../CHANGELOG.md)
- [Documentazione per sviluppatori](../../docs/README.md)
- [Registro di qualità](../../docs/PROJECT_QUALITY_LEDGER.md)
- [Segnala un problema](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues) · [Telegram](https://t.me/PretendWin11)

Sono benvenuti contributi e segnalazioni riproducibili. Prima di modificare il codice consulta le [linee guida di sviluppo](../../AGENTS.md) e il registro di qualità.

## Licenza e crediti

Il codice del tema è distribuito con licenza [GPL-3.0](../../LICENSE). Risorse di terze parti e immagini, caratteri e suoni Microsoft mantengono le rispettive condizioni; consulta [ATTRIBUTION.md](../../ATTRIBUTION.md) e le [note dei progetti a monte](../UPSTREAM.md). Il progetto è indipendente e non affiliato a Microsoft o KDE.
