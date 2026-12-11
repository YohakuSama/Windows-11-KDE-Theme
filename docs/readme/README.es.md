<h1 align="center">Windows 11 Theme for KDE Plasma</h1>

<p align="center">Una experiencia de escritorio inspirada en Windows 11 26H2, basada en los servicios nativos de KDE Plasma.</p>

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases"><img src="https://img.shields.io/github/v/release/YohakuSama/Windows-11-KDE-Theme?color=0078D4&style=flat-square" alt="Latest release" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square" alt="License: GPL-3.0" /></a>
  <a href="https://kde.org/plasma-desktop/"><img src="https://img.shields.io/badge/KDE%20Plasma-6.8-1D99F3?style=flat-square&logo=kde&logoColor=white" alt="KDE Plasma 6.8" /></a>
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/stargazers"><img src="https://img.shields.io/github/stars/YohakuSama/Windows-11-KDE-Theme?style=flat-square&logo=github" alt="GitHub Stars" /></a>
</p>

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Русский](README.ru.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · **Español** · [Português (Brasil)](README.pt-BR.md) · [Italiano](README.it.md)

<p align="center">
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest">Descargas</a> ·
  <a href="#instalación">Instalación</a> ·
  <a href="#solución-de-problemas">Solución de problemas</a> ·
  <a href="../../CHANGELOG.md">Registro de cambios</a> ·
  <a href="https://github.com/YohakuSama/Windows-11-KDE-Theme/issues">Informar de un problema</a>
</p>

<p align="center">
  <a href="https://t.me/PretendWin11"><img src="https://img.shields.io/badge/Telegram-%C3%9Anete%20al%20grupo%20de%20-26A5E4?style=for-the-badge&logo=telegram&logoColor=white" alt="Únete al grupo de Telegram" /></a>
</p>

![Escritorio](../../docs/screenshots/desktop.png)

Windows 11 Theme for KDE Plasma integra componentes del escritorio, extensiones nativas y recursos visuales. Plasma, KWin y las aplicaciones de KDE siguen siendo responsables de sus funciones habituales. La versión 2.0.0 unifica la preparación de paquetes para distintas distribuciones. El mismo paquete incluye los modos claro y oscuro.

## Qué incluye

- **Inicio y búsqueda:** aplicaciones ancladas, recomendaciones, lista de aplicaciones, búsqueda de archivos y aplicaciones, menús de cuenta y energía, y acciones contextuales.
- **Barra de tareas:** aplicaciones ancladas y en ejecución, grupos de ventanas, vistas previas, insignias y progreso, controles multimedia, listas de accesos directos, vista de tareas y mostrar escritorio.
- **Bandeja del sistema y ajustes rápidos:** iconos ocultos, Wi-Fi, Bluetooth, volumen, micrófono, brillo, batería, contenido multimedia, métodos de entrada y dispositivos extraíbles mediante servicios nativos de KDE.
- **Notificaciones y calendario:** avisos en pantalla, historial y acciones, indicador de notificaciones, calendario, zonas horarias, modo No molestar y sesiones de concentración.
- **Herramientas:** historial del portapapeles, selector de emojis, cuadro Ejecutar y menú contextual del escritorio.
- **Ventanas:** Alt+Tab, diseños de ajuste (Snap Layouts), atajos para colocar ventanas, decoraciones, esquinas redondeadas, sombras e indicadores de volumen y brillo (OSD).
- **Apariencia:** estilos Plasma y Qt/Kvantum coordinados, esquemas claro/oscuro, color de énfasis basado en el fondo, materiales inspirados en Mica y Acrylic, símbolos del sistema, fondos, cursores, fuentes y sonidos. Se conservan las identidades de las aplicaciones y de la configuración de KDE; se adaptan de forma limitada ciertos botones de la barra de título GTK.
- **Sesión:** pantalla de bloqueo nativa de KDE y animación de bienvenida KSplash después de iniciar sesión correctamente. Se mantienen el gestor de acceso, la animación de arranque y los perfiles del navegador.
- **Integración:** atajos de estilo Windows, servicios nativos de lanzamiento, red, multimedia, notificaciones y dispositivos de KDE, e interfaz en 11 idiomas.

Se adaptan determinados ajustes de Dolphin y Konsole al tema, sin sustituir las funciones nativas de estas aplicaciones.

## Atajos de teclado

Se configuran los atajos cuando los componentes correspondientes están disponibles. Las combinaciones ya ocupadas o aplicaciones de KDE ausentes pueden impedir su asignación.

| Atajo | Acción |
| --- | --- |
| `Win (Meta)` | Menú Inicio |
| `Win + S` | Búsqueda |
| `Win + A` | Ajustes rápidos |
| `Win + N` | Notificaciones y calendario |
| `Win + V` | Portapapeles y emojis |
| `Win + R` | Ejecutar |
| `Win + L` | Bloqueo |
| `Win + Tab / Alt + Tab` | Vista de tareas / cambio de ventana |
| `Win + Z` | Snap Layouts |
| `Win + X` | Menú de enlaces rápidos |
| `Win + Up / Down` | Ajustar, maximizar, restaurar o minimizar |
| `Win + D / Win + M` | Mostrar escritorio / minimizar todas las ventanas |
| `Ctrl + Shift + Esc` | Monitor del sistema |
| `PrtSc / Win + Shift + S` | Captura de región (Spectacle) |

## Requisitos

El entorno objetivo es KDE Plasma 6.8 en Wayland. Las extensiones nativas incluyen rutas de compatibilidad con KWin 6.6–6.8, pero su ABI debe coincidir con las versiones instaladas de Plasma, KWin y Qt. Elige el paquete de tu distribución y arquitectura. Las siete compilaciones de CI usan distribuciones x86_64 convencionales; no validan todos los sistemas derivados, GPU o sistemas inmutables. X11 queda fuera del objetivo. En Fedora Kinoite y otros sistemas atómicos no se aplican las instrucciones DNF habituales: no se ha validado la instalación con rpm-ostree.

## Instalación

Se recomienda el paquete nativo porque el tema contiene extensiones compiladas de Plasma y KWin, además de recursos gráficos. El gestor de paquetes controla los archivos del sistema, las dependencias, las actualizaciones y la eliminación. La herramienta `windows-11-kde-theme` gestiona por separado la configuración del usuario y sus copias de seguridad. Instalar el paquete no activa el tema. No combines una instalación mediante paquete con otra mediante el script genérico.

Para migrar desde una instalación antigua mediante script, recupera el escritorio y retira el tema con el desinstalador de esa versión antes de instalar el paquete nativo. No ejecutes el desinstalador antiguo sobre una instalación nativa activa.

### 1. Instalar el paquete nativo

Descarga de la [última versión publicada](https://github.com/YohakuSama/Windows-11-KDE-Theme/releases/latest) el paquete de tu sistema y `SHA256SUMS`. Abre un terminal en la carpeta de descarga y verifica los archivos:

```bash
sha256sum --ignore-missing -c SHA256SUMS
```

Comprueba que el paquete elegido aparece como OK. Si la suma no coincide, vuelve a descargarlo. Estos nombres son ejemplos de 2.0.0; usa el nombre exacto del archivo publicado si es distinto. Ejecuta solo el comando de tu distribución.

| Distribución | Comando |
| --- | --- |
| Fedora 44 | `sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc44.x86_64.rpm` |
| Fedora 45 | `sudo dnf install ./windows-11-kde-theme-2.0.0-1.fc45.x86_64.rpm` |
| Arch Linux | `sudo pacman -U ./windows-11-kde-theme-2.0.0-1-x86_64.pkg.tar.zst` |
| openSUSE Tumbleweed | `sudo zypper install ./windows-11-kde-theme-2.0.0-1.suse.x86_64.rpm` |
| Debian (forky / sid) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+debian_amd64.deb` |
| Ubuntu (rolling) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+ubuntu_amd64.deb` |
| KDE neon (User Edition) | `sudo apt install ./windows-11-kde-theme_2.0.0-1+neon_amd64.deb` |

Para una instalación normal, descarga el paquete principal `windows-11-kde-theme`. Los archivos `-debug` y `-dbgsym` contienen símbolos de depuración y no sustituyen al paquete principal.

Los DEB de Debian, Ubuntu y KDE neon no son intercambiables, ni tampoco los RPM de Fedora 44 y 45. Si no hay un paquete compatible, compílalo siguiendo la [guía detallada](REFERENCE.md) o utiliza el instalador desde las fuentes en una distribución convencional compatible. No omitas las comprobaciones de dependencias.

### NixOS

En NixOS utiliza Nix Profile o un módulo declarativo. El instalador genérico rechaza NixOS. Para un perfil de usuario, ejecuta esto en Bash; así las extensiones se compilan con la revisión de nixpkgs del sistema en ejecución:

```bash
revision="$(nixos-version --json | sed -n 's/.*"nixpkgsRevision"[[:space:]]*:[[:space:]]*"\([0-9a-f]\{40\}\)".*/\1/p')"
test -n "$revision" && nix profile install \
  --override-input nixpkgs "github:NixOS/nixpkgs/$revision" \
  "github:YohakuSama/Windows-11-KDE-Theme/v2.0.0#windows-11-kde-theme"
```

Para la instalación declarativa, añade `github:YohakuSama/Windows-11-KDE-Theme/v2.0.0` a las entradas de tu flake y haz que su entrada nixpkgs siga la del sistema. Importa `nixosModules.windows-modern` (o `homeModules.windows-modern` con Home Manager). En el módulo correspondiente:

```nix
windowsModern = {
  enable = true;
  flavor = "dark";
};
```

Reconstruye NixOS o Home Manager con tu flujo habitual. El paquete del sistema NixOS y Nix Profile requieren activación de usuario; Home Manager administra sus propios ajustes, así que no los mezcles con una activación imperativa. Tras actualizar NixOS, reconstruye el perfil con la nueva revisión de nixpkgs. Consulta la [guía](REFERENCE.md) para más opciones.

### Alternativa: instalar desde el código fuente

En distribuciones convencionales compatibles sin un paquete adecuado, usa las fuentes de la etiqueta estable. El script compila, instala y aplica el tema. Ejecútalo como tu usuario de escritorio, sin sudo; solicitará permisos para los componentes del sistema cuando hagan falta.

```bash
git clone --branch v2.0.0 --depth 1 https://github.com/YohakuSama/Windows-11-KDE-Theme.git
cd Windows-11-KDE-Theme
bash install.sh all --dark
```

Usa `--light` para el modo claro. Conserva el directorio de fuentes para desinstalar. Si falla algún componente, corrige el error antes de repetir la instalación o recupera la copia de seguridad. No des por completada una instalación parcial. Esta alternativa no se aplica a NixOS ni a sistemas inmutables.

### 2. Activar el tema tras instalar el paquete

En una sesión de Plasma iniciada, ejecuta este comando una vez con tu usuario habitual, sin sudo. La primera activación guarda una copia de la configuración original.

```bash
windows-11-kde-theme apply --dark
```

Para el modo claro usa `--light`. Añade `--no-layout-reset` si quieres conservar tus paneles. Cierra la sesión y vuelve a iniciarla para cargar las extensiones nativas de Plasma y KWin. El instalador desde las fuentes ya aplica el tema.

## Actualización y uso diario

Si usas un paquete nativo, instala primero la nueva versión compatible con el gestor de paquetes y sincroniza después tus ajustes con `upgrade`. Se conserva la copia original. Ejecuta estos comandos sin sudo:

| Comando | Función |
| --- | --- |
| `windows-11-kde-theme upgrade` | Sincronizar ajustes tras actualizar el paquete, sin perder el diseño de paneles ni la copia original. |
| `windows-11-kde-theme mode light` / `windows-11-kde-theme mode dark` | Alternar entre los modos claro y oscuro. |
| `windows-11-kde-theme transparency off` / `windows-11-kde-theme transparency on` | Desactivar o volver a activar la transparencia Mica/Acrylic del tema. |
| `windows-11-kde-theme status` / `windows-11-kde-theme --version` | Consultar versión, estado del usuario y ruta de las extensiones. |
| `windows-11-kde-theme deactivate` | Volver temporalmente a Breeze, conservando la copia. |
| `windows-11-kde-theme backups` | Enumerar las copias de configuración. |

Antepon `windows-11-kde-theme` a los subcomandos abreviados. También puedes elegir Windows 11 Light/Dark en Preferencias del sistema → Colores. Tras actualizar extensiones nativas, cierra la sesión y vuelve a entrar. En NixOS declarativo usa `windowsModern.flavor` y `windowsModern.transparency.enable`; actualiza la entrada del flake y reconstruye. Si instalaste mediante script, actualiza siguiendo el instalador de la versión deseada, sin superponer un paquete nativo.

## Solución de problemas

- **Falta el paquete o hay dependencias sin resolver:** comprueba distribución, arquitectura, Plasma/KWin/Qt y archivo elegido. Usa los repositorios correspondientes o compila para tu escritorio. No fuerces la instalación saltándote dependencias.
- **El aspecto no cambia tras instalar:** consulta `windows-11-kde-theme status`, activa el tema como usuario de escritorio y vuelve a iniciar sesión. Comprueba que usas Wayland; si solo cambia la disposición, revisa `--no-layout-reset`.
- **Faltan componentes, no cargan extensiones o persiste el aspecto anterior:** revisa la compatibilidad ABI y posibles instalaciones antiguas mezcladas. Instala el paquete adecuado, ejecuta `windows-11-kde-theme upgrade` y vuelve a iniciar sesión. En NixOS, recompila con el nixpkgs actual.
- **Menús negros, transparentes o mal renderizados:** prueba `windows-11-kde-theme transparency off`. Si continúa, usa `deactivate` o restaura el escritorio original. No borres toda la configuración de KDE.
- **Instalación por script interrumpida:** anota el componente que falló y conserva las fuentes y copias. Corrige la causa y reintenta, o usa el desinstalador de la misma versión.

Para informar de un error, recopila estos datos en la sesión afectada (status corresponde a instalaciones mediante paquete nativo):

```bash
cat /etc/os-release
uname -m
echo "$XDG_SESSION_TYPE"
plasmashell --version
kwin_wayland --version
windows-11-kde-theme status
journalctl --user -b -n 200 --no-pager
```

En [GitHub Issues](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues), incluye el comando fallido y su error, versión del tema, distribución, versiones del escritorio, GPU/controlador, resolución y escala, pasos de reproducción y captura o registro. Elimina datos privados y credenciales. Si no puedes entrar en el escritorio, conserva las copias e informa del fallo de inicio; no vacíes `~/.config`.

## Desinstalar y recuperar el escritorio

Con paquetes nativos o Nix Profile imperativo, recupera primero la configuración original como usuario de escritorio, mientras la herramienta siga instalada. Enumera las copias si necesitas elegir una:

```bash
windows-11-kde-theme backups
windows-11-kde-theme restore
```

Solo cuando se haya completado la restauración, elimina el paquete mediante el comando correspondiente:

| Distribución | Comando |
| --- | --- |
| Fedora | `sudo dnf remove windows-11-kde-theme` |
| Arch Linux | `sudo pacman -R windows-11-kde-theme` |
| openSUSE | `sudo zypper remove windows-11-kde-theme` |
| Debian / Ubuntu / KDE neon | `sudo apt purge windows-11-kde-theme` |
| Nix Profile | `nix profile remove windows-11-kde-theme` |

En Nix Profile, comprueba el nombre real de la entrada con `nix profile list`. En instalaciones declarativas, deshabilita o elimina el módulo y reconstruye. Si activaste el tema de forma imperativa, restaura antes de retirar el paquete. Los ajustes gestionados por Home Manager deben modificarse en su configuración.

Si eliminaste primero el paquete nativo, intenta ejecutar el script de recuperación guardado durante la activación, si existe:

```bash
~/.local/share/windows-modern/recovery/restore-desktop.sh
```

Si instalaste mediante `install.sh`, ejecuta el desinstalador de la misma versión desde su carpeta de fuentes y sigue la indicación de restauración:

```bash
bash uninstall.sh all
```

Si conservaste la copia o necesitas seleccionar otra:

```bash
bash uninstall.sh --list-backups
bash uninstall.sh --restore
```

La CLI nativa también admite `restore BACKUP_ID` después de listar `backups`. Cierra sesión y vuelve a entrar tras restaurar. Conserva las copias hasta comprobar el escritorio original. Si la recuperación falla o no hay copia, guarda los archivos existentes e informa del problema.

### Migración desde componentes opcionales antiguos

Si instalaste el antiguo PLM modificado, recupera el paquete original de tu distribución siguiendo la [guía de recuperación](REFERENCE.md#legacy-component-recovery). Antes de cambiar a estas fuentes, elimina `windowsModern.login.enable` y `windowsModern.boot.plymouth.enable` de tu configuración Nix y restablece los ajustes originales de Plymouth. Si añadiste manualmente la antigua hoja de estilos de Firefox, restaura tu copia de `chrome/userChrome.css` o retira solo las reglas añadidas y reinicia Firefox. La activación y la desinstalación normales del tema no modifican estos componentes ni los perfiles del navegador.

## Capturas de pantalla

| Claro | Oscuro |
| :---: | :---: |
| ![Escritorio](../../docs/screenshots/desktop-light.png) | ![Escritorio](../../docs/screenshots/desktop.png) |
| ![Menú Inicio](../../docs/screenshots/start-menu-light.png) | ![Menú Inicio](../../docs/screenshots/start-menu.png) |
| ![Búsqueda](../../docs/screenshots/search-light.png) | ![Búsqueda](../../docs/screenshots/search.png) |
| ![Ajustes rápidos](../../docs/screenshots/quick-settings-light.png) | ![Ajustes rápidos](../../docs/screenshots/quick-settings.png) |
| ![Notificaciones y calendario](../../docs/screenshots/notifications-calendar-light.png) | ![Notificaciones y calendario](../../docs/screenshots/notifications-calendar.png) |

Las capturas ilustran el diseño; la representación depende del compositor, GPU y escala. La [base de preparación de 2.0.0](https://github.com/YohakuSama/Windows-11-KDE-Theme/actions/runs/48790357036) superó la comprobación del repositorio y las siete compilaciones de paquetes nativos. Esto no certifica todos los entornos reales, NixOS ni los sistemas atómicos.

## Documentación y comunidad

- [Guía detallada de compilación, instalación y recuperación (inglés)](REFERENCE.md)
- [Registro de cambios](../../CHANGELOG.md)
- [Documentación de desarrollo](../../docs/README.md)
- [Registro de calidad](../../docs/PROJECT_QUALITY_LEDGER.md)
- [Informar de un problema](https://github.com/YohakuSama/Windows-11-KDE-Theme/issues) · [Telegram](https://t.me/PretendWin11)

Las contribuciones y los informes de errores reproducibles son bienvenidos. Consulta las [normas de desarrollo](../../AGENTS.md) y el registro de calidad antes de modificar código.

## Licencia y créditos

El código del tema se distribuye con [GPL-3.0](../../LICENSE). Los recursos de terceros, las imágenes, fuentes y sonidos de Microsoft conservan sus propias condiciones; consulta [ATTRIBUTION.md](../../ATTRIBUTION.md) y los [avisos de proyectos de origen](../UPSTREAM.md). Es un proyecto independiente, sin afiliación con Microsoft ni KDE.
