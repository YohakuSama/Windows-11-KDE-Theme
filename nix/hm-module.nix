# SPDX-License-Identifier: GPL-3.0-or-later
# Declarative Home Manager module for Windows 11 Theme for KDE Plasma.
# Supports dynamic wallpaper/manual accent, mutable Kvantum/Aurorae runtime targets,
# verified 26H2 native assets, safe rollback, and coexistence with install-nixos.sh.
{ repoRoot ? ../. }:
{ config, lib, pkgs, ... }:
let
  cfg = config.windowsModern;
  wmPkgs = import ./packages.nix { inherit pkgs repoRoot; };
  qtPluginPrefix = pkgs.kdePackages.qtbase.qtPluginPrefix;
  bundledAssets = repoRoot + "/native-assets";
  effectiveAssetSource =
    if cfg.privateAssets.source != null then cfg.privateAssets.source
    else if builtins.pathExists (bundledAssets + "/core/manifest.json") then bundledAssets
    else null;

  privatePkg = lib.optional cfg.privateAssets.enable (wmPkgs.buildPrivateAssets {
    source = effectiveAssetSource;
    inherit (cfg.privateAssets) installFonts installCursors installSounds;
  });

  pluginDrvs = [
    wmPkgs.icontasks
    wmPkgs.systemtray
    wmPkgs.contextmenu
    wmPkgs.kvantum
  ] ++ lib.optional cfg.roundedCorners.enable wmPkgs.roundedcorners;

  pluginSearchPath = lib.concatMapStringsSep ":" (drv: "${drv}/${qtPluginPrefix}") pluginDrvs;

  schemeName = if cfg.flavor == "light" then "WindowsModernLight" else "WindowsModernDark";
  plasmaThemeName = if cfg.flavor == "light" then "Windows-modern-light" else "Windows-modern-dark";
  iconThemeName = if cfg.flavor == "light" then "windows-modern-light" else "windows-modern";
  widgetStyleName = if cfg.flavor == "light" then "kvantum" else "kvantum-dark";
  auroraeThemeName = "__aurorae__svg__windows-modern-${cfg.flavor}-aurorae";
  kvantumThemeVariant = "Windows-modern";
  cursorThemeName = "Windows-Modern-26H2";
  soundThemeName =
    if cfg.flavor == "light" then "windows-modern-light" else "windows-modern";
in
{
  options.windowsModern = import ./options.nix {
    inherit lib;
    isNixOS = false;
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = (!cfg.privateAssets.enable) || (effectiveAssetSource != null);
        message = "windowsModern.privateAssets.source must point to a pre-bundled ./native-assets directory containing core/manifest.json.";
      }
    ];

    home.packages = [
      (wmPkgs.mkSuite {
        privatePackages = privatePkg;
        includeRoundedCorners = cfg.roundedCorners.enable;
      })
    ];

    fonts.fontconfig.enable = lib.mkIf (cfg.privateAssets.enable && cfg.privateAssets.installFonts) (lib.mkDefault true);

    home.sessionVariables = {
      QT_PLUGIN_PATH = "${pluginSearchPath}\${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}";
      QT_NO_SYNTHESIZED_BOLD = "1";
    };

    systemd.user.sessionVariables = {
      QT_PLUGIN_PATH = "${pluginSearchPath}\${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}";
      QT_NO_SYNTHESIZED_BOLD = "1";
    };

    home.activation.windowsModernSync = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      wm_config="''${XDG_CONFIG_HOME:-$HOME/.config}"
      wm_data="''${XDG_DATA_HOME:-$HOME/.local/share}"
      wm_state="''${XDG_STATE_HOME:-$HOME/.local/state}"

      # Coexistence guard: never clobber an active imperative test snapshot.
      if [ -f "$wm_state/windows-modern-nixos-test/original/manifest.json" ] || \
         [ -f "$wm_state/windows-modern-nixos-test/owned-state" ]; then
        echo "Windows Modern (Home Manager): active imperative snapshot detected; run 'windows-11-kde-theme restore' first to preserve rollback state."
      else
        mkdir -p "$wm_config/Kvantum" \
                 "$wm_data/color-schemes" \
                 "$wm_data/aurorae/themes" \
                 "$wm_data/plasma/desktoptheme" \
                 "$wm_data/windows-modern" \
                 "$wm_state/windows-modern-declarative"

        # Stage writable copies (never read-only store symlinks) for surfaces that
        # dynamic wallpaper accent & material transactions update atomically at runtime.
        rm -rf "$wm_config/Kvantum/Windows-modern"
        cp -rL "${wmPkgs.theme}/share/Kvantum/Windows-modern" "$wm_config/Kvantum/Windows-modern"
        chmod -R u+w "$wm_config/Kvantum/Windows-modern"

        for cs in WindowsModernDark.colors WindowsModernLight.colors; do
          cp -fL "${wmPkgs.theme}/share/color-schemes/$cs" "$wm_data/color-schemes/$cs"
          chmod 0644 "$wm_data/color-schemes/$cs"
        done

        for mode in dark light; do
          rm -rf "$wm_data/aurorae/themes/windows-modern-$mode-aurorae"
          cp -rL "${wmPkgs.theme}/share/aurorae/themes/windows-modern-$mode-aurorae" \
                 "$wm_data/aurorae/themes/windows-modern-$mode-aurorae"
          chmod -R u+w "$wm_data/aurorae/themes/windows-modern-$mode-aurorae"

          rm -rf "$wm_data/plasma/desktoptheme/Windows-modern-$mode"
          cp -rL "${wmPkgs.theme}/share/plasma/desktoptheme/Windows-modern-$mode" \
                 "$wm_data/plasma/desktoptheme/Windows-modern-$mode"
          chmod -R u+w "$wm_data/plasma/desktoptheme/Windows-modern-$mode"
        done

        printf '[General]\ntheme=%s\n' "${kvantumThemeVariant}" > "$wm_config/Kvantum/kvantum.kvconfig"

        kwrite="${pkgs.kdePackages.kconfig}/bin/kwriteconfig6"
        "$kwrite" --file kdeglobals --group General --key ColorScheme "${schemeName}"
        "$kwrite" --file kdeglobals --group Icons --key Theme "${iconThemeName}"
        "$kwrite" --file kcmicons --group Icons --key Theme "${iconThemeName}"
        "$kwrite" --file kdeglobals --group KDE --key widgetStyle "${widgetStyleName}"
        "$kwrite" --file kdeglobals --group KDE --key LookAndFeelPackage "org.kde.windowsmodern.dark"
        "$kwrite" --file kdeglobals --group WindowsModernAccent --key ShowAccentOnTitleBarsAndBorders --type bool ${lib.boolToString cfg.showAccentOnTitleBarsAndBorders}
        "$kwrite" --file kdeglobals --group WindowsModernAccent --key ShowAccentOnStartAndTaskbar --type bool ${lib.boolToString cfg.showAccentOnStartAndTaskbar}
        "$kwrite" --file plasmarc --group Theme --key name "${plasmaThemeName}"
        "$kwrite" --file kcminputrc --group Mouse --key cursorTheme "${cursorThemeName}"
        "$kwrite" --file kwinrc --group org.kde.kdecoration2 --key library "org.kde.kwin.aurorae"
        "$kwrite" --file kwinrc --group org.kde.kdecoration2 --key theme "${auroraeThemeName}"
        "$kwrite" --file kwinrc --group Plugins --key blurEnabled --type bool ${lib.boolToString cfg.transparency.enable}
        "$kwrite" --file kwinrc --group Plugins --key contrastEnabled --type bool ${lib.boolToString cfg.transparency.enable}
        "$kwrite" --file kwinrc --group Plugins --key kwin_effect_windowsmodern_cornersEnabled --type bool ${lib.boolToString cfg.roundedCorners.enable}
        "$kwrite" --file kwinrc --group Plugins --key minimizeallEnabled --type bool ${lib.boolToString cfg.shortcuts.enable}
        for wm_ks in org.kde.windowsmodern.osd org.kde.windowsmodern.snapkeys org.kde.windowsmodern.snaplayouts; do
          "$kwrite" --file kwinrc --group Plugins --key "''${wm_ks}Enabled" --type bool ${lib.boolToString cfg.shortcuts.enable}
        done
        "$kwrite" --file kwinrc --group TabBox --key LayoutName "org.kde.windowsmodern.alttab"
        "$kwrite" --file kwinrc --group TabBox --key MultiScreenMode "1"
        "$kwrite" --file kwinrc --group Plugins --key slidingpopupsEnabled --type bool true
        "$kwrite" --file kwinrc --group Effect-slidingpopups --key SlideInTime "250"
        "$kwrite" --file kwinrc --group Effect-slidingpopups --key SlideOutTime "167"
        kread="${pkgs.kdePackages.kconfig}/bin/kreadconfig6"
        wm_popup_pos="$("$kread" --file plasmanotifyrc --group Notifications --key PopupPosition)"
        if [ -z "$wm_popup_pos" ] || [ "$wm_popup_pos" = "CloseToWidget" ]; then
          "$kwrite" --file plasmanotifyrc --group Notifications --key PopupPosition "BottomRight"
        fi
        if [ -z "$("$kread" --file plasmanotifyrc --group Notifications --key ShowPopupTimeout)" ]; then
          "$kwrite" --file plasmanotifyrc --group Notifications --key ShowPopupTimeout --type bool false
        fi
        if [ -z "$("$kread" --file plasmanotifyrc --group Notifications --key LowPriorityHistory)" ]; then
          "$kwrite" --file plasmanotifyrc --group Notifications --key LowPriorityHistory --type bool true
        fi

        ${if (cfg.privateAssets.enable && cfg.privateAssets.installSounds) then ''
          "$kwrite" --notify --file kdeglobals --group Sounds --key Theme "${soundThemeName}"
          "$kwrite" --notify --file kdeglobals --group Sounds --key Enable --type bool true
          if [ ! -L "$wm_config/plasma_workspace.notifyrc" ]; then
            kread="${pkgs.kdePackages.kconfig}/bin/kreadconfig6"
            if [ -z "$("$kread" --file plasma_workspace.notifyrc --group Event/startkde --key Action)" ]; then
              "$kwrite" --file plasma_workspace.notifyrc --group Event/startkde --key Action "Sound"
            fi
            if [ -z "$("$kread" --file plasma_workspace.notifyrc --group Event/notification --key Action)" ]; then
              "$kwrite" --file plasma_workspace.notifyrc --group Event/notification --key Action "Popup|Sound"
              "$kwrite" --file plasma_workspace.notifyrc --group Event/notification --key Sound "message-new-instant"
            fi
            for wm_dev_ev in deviceAdded deviceRemoved; do
              if [ -z "$("$kread" --file plasma_workspace.notifyrc --group "Event/$wm_dev_ev" --key Action)" ]; then
                "$kwrite" --file plasma_workspace.notifyrc --group "Event/$wm_dev_ev" --key Action "Sound"
              fi
            done
          fi
        '' else ''
          kread="${pkgs.kdePackages.kconfig}/bin/kreadconfig6"
          wm_cur_sound="$("$kread" --file kdeglobals --group Sounds --key Theme)"
          if [ "$wm_cur_sound" = "windows-modern" ] || [ "$wm_cur_sound" = "windows-modern-light" ]; then
            "$kwrite" --notify --file kdeglobals --group Sounds --key Theme "ocean"
          fi
          if [ ! -L "$wm_config/plasma_workspace.notifyrc" ] && [ -f "$wm_config/plasma_workspace.notifyrc" ]; then
            if [ "$("$kread" --file plasma_workspace.notifyrc --group Event/startkde --key Action)" = "Sound" ]; then
              "$kwrite" --file plasma_workspace.notifyrc --group Event/startkde --key Action --delete
            fi
            if [ "$("$kread" --file plasma_workspace.notifyrc --group Event/notification --key Action)" = "Popup|Sound" ]; then
              "$kwrite" --file plasma_workspace.notifyrc --group Event/notification --key Action --delete
              "$kwrite" --file plasma_workspace.notifyrc --group Event/notification --key Sound --delete
            fi
            for wm_dev_ev in deviceAdded deviceRemoved; do
              if [ "$("$kread" --file plasma_workspace.notifyrc --group "Event/$wm_dev_ev" --key Action)" = "Sound" ]; then
                "$kwrite" --file plasma_workspace.notifyrc --group "Event/$wm_dev_ev" --key Action --delete
              fi
            done
          fi
        ''}

        if [ "${lib.boolToString cfg.transparency.enable}" = "true" ]; then
          rm -f "$wm_data/windows-modern/transparency-off"
          "$kwrite" --file kwinrc --group Effect-blur --key BlurStrength 15
          "$kwrite" --file kwinrc --group Effect-blur --key NoiseStrength 0
        else
          printf 'blurEnabled=true\n' > "$wm_data/windows-modern/transparency-off"
          for kv in "$wm_config/Kvantum/Windows-modern/"*.kvconfig; do
            [ -f "$kv" ] && sed -i -E 's/^(blurring|popup_blurring|blur_translucent)=.*/\1=false/' "$kv"
          done
          for variant in dark light; do
            dt="$wm_data/plasma/desktoptheme/Windows-modern-$variant"
            for role in dialogs/background.svg widgets/panel-background.svg widgets/tooltip.svg; do
              for sub in "" translucent/; do
                [ -f "$dt/$sub$role" ] && cp -f "$dt/solid/$role" "$dt/$sub$role"
              done
            done
          done
        fi

        wm_py="${wmPkgs.theme}/share/windows-modern/runtime-bin/python3"
        ${lib.optionalString (cfg.accent != "auto") ''
          "$wm_py" -I "${wmPkgs.theme}/share/windows-modern/scripts/theme/accent-control.py" \
            "${cfg.flavor}" manual -- "${cfg.accent}" >/dev/null 2>&1 || true
        ''}
        ${lib.optionalString (cfg.accent == "auto") ''
          "$wm_py" -I "${wmPkgs.theme}/share/windows-modern/scripts/theme/accent-control.py" \
            "${cfg.flavor}" automatic >/dev/null 2>&1 || true
        ''}

        ${lib.optionalString cfg.shortcuts.enable ''
          "$wm_py" -I "${wmPkgs.theme}/share/windows-modern/scripts/windows-shortcuts.py" \
            apply --group shortcuts >/dev/null 2>&1 || true
          "$wm_py" -I "${wmPkgs.theme}/share/windows-modern/scripts/windows-shortcuts.py" \
            apply --group apps >/dev/null 2>&1 || true
          if [ -f "$wm_config/plasma-org.kde.plasma.desktop-appletsrc" ] && \
             ! "${pkgs.systemd}/bin/busctl" --user status org.kde.plasmashell >/dev/null 2>&1; then
            "$wm_py" -I "${wmPkgs.theme}/share/windows-modern/scripts/windows-shortcuts.py" \
              tray-apply >/dev/null 2>&1 || true
          fi
          "$wm_py" -I "${wmPkgs.theme}/share/windows-modern/scripts/windows-shortcuts.py" \
            shell-extras-apply >/dev/null 2>&1 || true
        ''}

        PATH="$PATH:/run/current-system/sw/bin:/etc/profiles/per-user/''${USER:-$(id -un)}/bin:${pkgs.kdePackages.kconfig}/bin" \
          "$wm_py" -I "${wmPkgs.theme}/share/windows-modern/scripts/app-appearance.py" \
          apply >/dev/null 2>&1 || true

        if "${pkgs.systemd}/bin/busctl" --user status org.kde.KWin >/dev/null 2>&1; then
          "${pkgs.systemd}/bin/busctl" --user call org.kde.KWin /KWin org.kde.KWin reconfigure >/dev/null 2>&1 || true
          ${lib.optionalString cfg.roundedCorners.enable ''
            "${pkgs.systemd}/bin/busctl" --user call org.kde.KWin /Effects org.kde.kwin.Effects loadEffect s kwin_effect_windowsmodern_corners >/dev/null 2>&1 || true
          ''}
          ${lib.optionalString cfg.shortcuts.enable ''
            "${pkgs.systemd}/bin/busctl" --user call org.kde.KWin /Scripting org.kde.kwin.Scripting start >/dev/null 2>&1 || true
          ''}
        fi

        printf '{"managedBy":"home-manager","flavor":"%s","accent":"%s"}\n' \
          "${cfg.flavor}" "${cfg.accent}" > "$wm_state/windows-modern-declarative/state.json"
      fi
    '';
  };
}
