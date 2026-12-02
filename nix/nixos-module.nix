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

  konsoleLauncher = lib.optional cfg.apps.konsole.enable (
    let
      konsolePkg = import ./konsole-chrome.nix {
        nixpkgsPath = pkgs.path;
        konsoleVersion = pkgs.kdePackages.konsole.version;
      };
    in
    pkgs.writeShellScriptBin "windows-modern-konsole" ''
      export WM_KONSOLE_CHROME=1
      exec ${konsolePkg}/bin/konsole --separate --hide-menubar --hide-toolbars --show-tabbar "$@"
    ''
  );

  dolphinLauncher = lib.optional cfg.apps.dolphin.enable (
    let
      dolphinPkg = import ./dolphin-chrome.nix {
        nixpkgsPath = pkgs.path;
        dolphinVersion = pkgs.kdePackages.dolphin.version;
      };
    in
    pkgs.writeShellScriptBin "windows-modern-dolphin" ''
      export WM_EXPLORER_CHROME=1
      exec ${dolphinPkg}/bin/dolphin --new-window "$@"
    ''
  );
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
        message = "windowsModern.privateAssets.source must point to ./native-assets or an unpacked Windows 11 26H2 directory.";
      }
    ];

    environment.systemPackages = [
      wmPkgs.cli
      wmPkgs.theme
      wmPkgs.icontasks
      wmPkgs.systemtray
      wmPkgs.contextmenu
      wmPkgs.kvantum
      wmPkgs.translations
    ]
    ++ lib.optional cfg.roundedCorners.enable wmPkgs.roundedcorners
    ++ privatePkg
    ++ konsoleLauncher
    ++ dolphinLauncher;

    environment.pathsToLink = [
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

    environment.sessionVariables.QT_NO_SYNTHESIZED_BOLD = lib.mkDefault "1";

    boot.plymouth = lib.mkIf cfg.boot.plymouth.enable {
      enable = lib.mkDefault true;
      theme = lib.mkDefault "windows-modern";
      themePackages = [ wmPkgs.plymouth ];
    };
  };
}
