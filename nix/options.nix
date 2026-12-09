# SPDX-License-Identifier: GPL-3.0-or-later
# Shared declarative option definitions for NixOS and Home Manager modules,
# modeled on catppuccin/nix (https://github.com/catppuccin/nix).
{ lib, isNixOS ? false }:
let
  inherit (lib) mkEnableOption mkOption types;
in
{
  enable = mkEnableOption "Windows 11 Theme for KDE Plasma (based on Windows 11 26H2, with integrated Light and Dark modes)";

  flavor = mkOption {
    type = types.enum [ "dark" "light" ];
    default = "dark";
    example = "light";
    description = "Default Windows 11 26H2 appearance flavor (dark or light).";
  };

  accent = mkOption {
    type = types.str;
    default = "auto";
    example = "#0078D4";
    description = ''
      Accent color selection: "auto" for automatic Windows 11 26H2 wallpaper extraction
      (uxtheme.dll CIELAB/HSL + ICC LUT pipeline), or an explicit "#RRGGBB" / "R,G,B" color.
    '';
  };

  showAccentOnTitleBarsAndBorders = mkOption {
    type = types.bool;
    default = false;
    description = "Apply the active Windows accent color to active window borders and titlebars.";
  };

  showAccentOnStartAndTaskbar = mkOption {
    type = types.bool;
    default = false;
    description = "Apply 26H2 AccentAcrylicInAppFillColorBaseBrush to the taskbar.";
  };

  transparency = {
    enable = mkOption {
      type = types.bool;
      default = true;
      description = "Enable GPU-accelerated Mica, Acrylic LuminosityBlend, BlurBehind, and 2% noise grain.";
    };
  };

  roundedCorners = {
    enable = mkOption {
      type = types.bool;
      default = true;
      description = "Enable the KWin 6 compositor window rounded corners, 1px stroke, and elevation shadow effect.";
    };
  };

  shortcuts = {
    enable = mkOption {
      type = types.bool;
      default = true;
      description = "Configure Windows 11 shell shortcuts (Win+A, Win+N, Win+V, Win+R, Win+Tab, Ctrl+Shift+Esc).";
    };
  };

  privateAssets = {
    enable = mkOption {
      type = types.bool;
      default = true;
      description = ''
        Deploy verified Windows 11 26H2 (Build 26300.9974) icons, shell assets, cursors,
        wallpapers, sounds, and fonts (from pre-bundled ./native-assets or a local 26H2 path).
      '';
    };

    source = mkOption {
      type = types.nullOr types.path;
      default = null;
      example = lib.literalExpression "/etc/nixos/secrets/windows11-26h2";
      description = "Path to pre-bundled ./native-assets or an unpacked local Windows 11 26H2 directory (auto-detected from ./native-assets when present).";
    };

    installFonts = mkOption {
      type = types.bool;
      default = true;
      description = "Import Segoe UI, Segoe UI Variable, Segoe Fluent Icons, Cascadia Mono, and Consolas when privateAssets.enable is true.";
    };

    installCursors = mkOption {
      type = types.bool;
      default = true;
      description = "Build and install the Windows-Modern-26H2 multi-DPI XCursor theme when privateAssets.enable is true.";
    };

    installSounds = mkOption {
      type = types.bool;
      default = true;
      description = "Install mapped Windows 11 26H2 Freedesktop sound theme events when privateAssets.enable is true.";
    };
  };
} // lib.optionalAttrs isNixOS {
  boot = {
    plymouth = {
      enable = mkOption {
        type = types.bool;
        default = false;
        description = "Enable the Windows 11 26H2 Plymouth boot splash theme.";
      };
    };
  };

  login = {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = "Install look-and-feel login/splash packages system-wide for display managers.";
    };
  };
}
