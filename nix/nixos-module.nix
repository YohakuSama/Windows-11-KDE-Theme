# SPDX-License-Identifier: GPL-3.0-or-later
# Declarative NixOS module for Windows 11 Theme for KDE Plasma.
{ repoRoot ? ../. }:
{ config, lib, pkgs, ... }:
let
  cfg = config.windowsModern;
  wmPkgs = import ./packages.nix { inherit pkgs repoRoot; };
  bundledAssets = repoRoot + "/native-assets";
  effectiveAssetSource =
    if cfg.privateAssets.source != null then cfg.privateAssets.source
    else if builtins.pathExists (bundledAssets + "/core/manifest.json") then bundledAssets
    else null;

  privatePkg = lib.optional (cfg.privateAssets.enable) (wmPkgs.buildPrivateAssets {
    source = effectiveAssetSource;
    inherit (cfg.privateAssets) installFonts installCursors installSounds;
  });

  suitePkg = wmPkgs.mkSuite {
    privatePackages = privatePkg;
    includeRoundedCorners = cfg.roundedCorners.enable;
  };
in
{
  options.windowsModern = import ./options.nix {
    inherit lib;
    isNixOS = true;
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = (!cfg.privateAssets.enable) || (effectiveAssetSource != null);
        message = "windowsModern.privateAssets.source must point to a pre-bundled ./native-assets directory containing core/manifest.json.";
      }
    ];

    environment.systemPackages = [ suitePkg ];

    environment.pathsToLink = [
      "/${pkgs.kdePackages.qtbase.qtPluginPrefix}"
      "/share/plasma"
      "/share/kwin"
      "/share/aurorae"
      "/share/color-schemes"
      "/share/Kvantum"
      "/share/icons"
      "/share/wallpapers"
      "/share/locale"
      "/share/sounds"
      "/share/windows-modern"
    ];

    fonts.packages = lib.mkIf (cfg.privateAssets.enable && cfg.privateAssets.installFonts) privatePkg;

    environment.sessionVariables = {
      QT_PLUGIN_PATH = [ "${suitePkg}/share/windows-modern/qt-plugins" ];
      QT_NO_SYNTHESIZED_BOLD = lib.mkDefault "1";
    };

    boot.plymouth = lib.mkIf cfg.boot.plymouth.enable {
      enable = lib.mkDefault true;
      theme = lib.mkDefault "windows-modern";
      themePackages = [ wmPkgs.plymouth ];
    };
  };
}
