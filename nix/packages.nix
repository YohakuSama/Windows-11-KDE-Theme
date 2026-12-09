# SPDX-License-Identifier: GPL-3.0-or-later
# Declarative package builders reusing the single-source materializer,
# appearance-packages.py, translations compiler, and native C++/KWin6 plugin recipes.
{ pkgs, repoRoot ? ../. }:
let
  lib = pkgs.lib;
  k = pkgs.kdePackages;
  qtPluginPrefix = k.qtbase.qtPluginPrefix;

  metaJsonPath =
    if builtins.pathExists (repoRoot + "/platform/plasma/globaltheme/metadata.json")
    then repoRoot + "/platform/plasma/globaltheme/metadata.json"
    else repoRoot + "/plasma/look-and-feel/org.kde.windowsmodern.dark/metadata.json";
  themeVersion = (builtins.fromJSON (builtins.readFile metaJsonPath)).KPlugin.Version;

  pythonEnv = pkgs.python3.withPackages (ps: [
    ps.pillow
    ps.fonttools
    ps.pygobject3
  ]);

  cleanRepo = lib.cleanSourceWith {
    src = repoRoot;
    filter = path: type:
      let
        n = baseNameOf path;
        rel = lib.removePrefix (toString repoRoot + "/") (toString path);
      in
      !(n == ".git"
        || n == "__pycache__"
        || n == "wm-build"
        || n == "build"
        || n == "dist"
        || (type == "directory" && lib.hasPrefix "build-" n)
        || rel == "26H2"
        || lib.hasPrefix "26H2/" rel
        || rel == "native-assets"
        || lib.hasPrefix "native-assets/" rel);
  };

  # Materialize untracked native packages from canonical core/modules/platform/packaging
  # sources when building from a Git checkout; no-op on already-materialized archives.
  materializedSrc = pkgs.runCommand "windows-modern-materialized-src-${themeVersion}" {
    nativeBuildInputs = [ pythonEnv ];
  } ''
    cp -rP ${cleanRepo} "$out"
    chmod -R u+w "$out"
    if [ -f "$out/core/source-map.json" ]; then
      python3 -I "$out/scripts/materialize-modules.py" --write
    fi
  '';

  plasmaBuildInputs = with k; [
    qtbase qtdeclarative kconfig ki18n kio kservice kwindowsystem kxmlgui
    kglobalaccel knotifications kpackage kiconthemes kjobwidgets kitemmodels
    libplasma plasma-workspace plasma-activities plasma-activities-stats libksysguard
  ];

  buildPlasmaPlugin = { pname, subPath, pluginId, namespace ? "applets" }:
    pkgs.stdenv.mkDerivation {
      pname = "windows-modern-${pname}";
      version = "${themeVersion}-plasma${k.plasma-workspace.version}";
      src = "${materializedSrc}/${subPath}";
      nativeBuildInputs = [ pkgs.cmake pkgs.ninja k.extra-cmake-modules k.qttools pythonEnv ];
      buildInputs = plasmaBuildInputs;
      dontUseCmakeConfigure = true;
      dontUseNinjaBuild = true;
      dontUseNinjaInstall = true;
      dontWrapQtApps = true;
      configurePhase = ''
        runHook preConfigure
        cmake -S . -B wm-build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$out"
        runHook postConfigure
      '';
      buildPhase = ''
        runHook preBuild
        cmake --build wm-build --parallel "$NIX_BUILD_CORES"
        runHook postBuild
      '';
      installPhase = ''
        runHook preInstall
        cmake --install wm-build
        if [ ! -e "$out/${qtPluginPrefix}/plasma/${namespace}/${pluginId}.so" ] && [ -f "wm-build/lib/plasma/${namespace}/${pluginId}.so" ]; then
          install -Dm755 "wm-build/lib/plasma/${namespace}/${pluginId}.so" "$out/${qtPluginPrefix}/plasma/${namespace}/${pluginId}.so"
        fi
        runHook postInstall
      '';
    };

  icontasks = buildPlasmaPlugin {
    pname = "icontasks";
    subPath = "plasma/applets/org.kde.windowsmodern.icontasks";
    pluginId = "org.kde.windowsmodern.icontasks";
  };

  systemtray = buildPlasmaPlugin {
    pname = "systemtray";
    subPath = "plasma/applets/org.kde.windowsmodern.systemtray";
    pluginId = "org.kde.windowsmodern.systemtray";
  };

  contextmenu = buildPlasmaPlugin {
    pname = "contextmenu";
    subPath = "plasma/containmentactions/org.kde.windowsmodern.contextmenu";
    pluginId = "org.kde.windowsmodern.contextmenu";
    namespace = "containmentactions";
  };

  roundedcorners = pkgs.stdenv.mkDerivation {
    pname = "windows-modern-roundedcorners";
    version = "${themeVersion}-kwin${k.kwin.version}";
    src = "${materializedSrc}/plasma/kwineffects/org.kde.windowsmodern.roundedcorners";
    nativeBuildInputs = [ pkgs.cmake pkgs.ninja pkgs.pkg-config k.extra-cmake-modules k.qttools ];
    buildInputs = plasmaBuildInputs ++ [
      k.kwin k.kdecoration
      pkgs.wayland pkgs.libepoxy pkgs.libdrm
      pkgs.vulkan-headers pkgs.vulkan-loader
      (pkgs.libxcb or pkgs.xorg.libxcb)
    ];
    dontUseCmakeConfigure = true;
    dontUseNinjaBuild = true;
    dontUseNinjaInstall = true;
    dontWrapQtApps = true;
    configurePhase = ''
      runHook preConfigure
      cmake -S . -B wm-build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$out"
      runHook postConfigure
    '';
    buildPhase = ''
      runHook preBuild
      cmake --build wm-build --parallel "$NIX_BUILD_CORES"
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      so_path="$(find wm-build -name 'kwin_effect_windowsmodern_corners.so' -print -quit)"
      [ -n "$so_path" ] || { echo "Missing built kwin_effect_windowsmodern_corners.so" >&2; exit 1; }
      install -Dm755 "$so_path" "$out/${qtPluginPrefix}/kwin/effects/plugins/kwin_effect_windowsmodern_corners.so"
      runHook postInstall
    '';
  };

  stockKvantum = pkgs.qt6Packages.qtstyleplugin-kvantum;
  kvantum = if stockKvantum.version == "1.1.9" then
    stockKvantum.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ "${materializedSrc}/app-decorations/kvantum/live-reload-1.1.9.patch" ];
    })
  else
    stockKvantum;

  translations = pkgs.runCommand "windows-modern-translations-${themeVersion}" {
    nativeBuildInputs = [ pythonEnv pkgs.gettext ];
  } ''
    mkdir -p "$out/share/locale"
    python3 "${materializedSrc}/scripts/install-translations.py" --locale-dir "$out/share/locale"
  '';

  cli = pkgs.runCommand "windows-11-kde-theme-cli-${themeVersion}" { } ''
    install -Dm755 "${materializedSrc}/scripts/windows-11-kde-theme" "$out/bin/windows-11-kde-theme"
  '';

  # Pure declarative appearance package (Plasma desktoptheme dark/light, unified look-and-feel,
  # Aurorae decorations, color schemes, Kvantum themes, pure QML applets, panel layout,
  # lockscreen shell, KWin scripts/switcher, icons, and runtime helpers).
  theme = pkgs.stdenvNoCC.mkDerivation {
    pname = "windows-modern-theme";
    version = themeVersion;
    src = materializedSrc;
    nativeBuildInputs = [ pythonEnv pkgs.makeWrapper ];
    dontBuild = true;
    installPhase = ''
      runHook preInstall
      stage="$(mktemp -d)"
      python3 scripts/theme/appearance-packages.py "$stage" --component runtime

      mkdir -p "$out/share/plasma/plasmoids" \
               "$out/share/plasma/layout-templates" \
               "$out/share/plasma/shells" \
               "$out/share/kwin/scripts" \
               "$out/share/kwin/tabbox" \
               "$out/share/aurorae" \
               "$out/share/icons" \
               "$out/share/wallpapers" \
               "$out/share/windows-modern"

      cp -r "$stage/desktoptheme" "$out/share/plasma/desktoptheme"
      cp -r "$stage/look-and-feel" "$out/share/plasma/look-and-feel"
      cp -r "$stage/aurorae" "$out/share/aurorae/themes"
      cp -r "$stage/color-schemes" "$out/share/color-schemes"
      cp -r "$stage/Kvantum" "$out/share/Kvantum"
      rm -rf "$stage"

      for qmlApplet in digitalclock search showdesktop startmenu taskview; do
        applet="plasma/applets/org.kde.windowsmodern.$qmlApplet"
        [ -d "$applet" ] || continue
        cp -r "$applet" "$out/share/plasma/plasmoids/$(basename "$applet")"
      done
      cp -r plasma/layout-templates/org.kde.windowsmodern.panel "$out/share/plasma/layout-templates/"
      cp -r plasma/shells/org.kde.windowsmodern.lockscreen "$out/share/plasma/shells/"

      for kscript in plasma/kwinscripts/*; do
        [ -d "$kscript" ] || continue
        cp -r "$kscript" "$out/share/kwin/scripts/$(basename "$kscript")"
      done
      if [ -d plasma/windowswitcher/org.kde.windowsmodern.alttab ]; then
        cp -r plasma/windowswitcher/org.kde.windowsmodern.alttab "$out/share/kwin/tabbox/"
      fi

      cp -r icons/windows-modern "$out/share/icons/windows-modern"
      cp -r icons/windows-modern-light "$out/share/icons/windows-modern-light"

      printf '%s\n' "${themeVersion}" > "$out/share/windows-modern/VERSION"
      cp -rL scripts "$out/share/windows-modern/scripts"
      # Source-map aliases in scripts/ point back into the editable source tree.
      # Nix runtime outputs must contain regular files, never those source links.
      remaining_script_link="$(find "$out/share/windows-modern/scripts" -type l -print -quit)"
      if [ -n "$remaining_script_link" ]; then
        echo "Nix runtime scripts contain a source symlink: $remaining_script_link" >&2
        exit 1
      fi
      cp -rL color-schemes "$out/share/windows-modern/color-schemes"
      cp -rL config "$out/share/windows-modern/config"
      mkdir -p "$out/share/windows-modern/runtime-bin"
      makeWrapper "${pythonEnv}/bin/python3" "$out/share/windows-modern/runtime-bin/python3" \
        --prefix GI_TYPELIB_PATH : "${lib.getLib pkgs.glib}/lib/girepository-1.0:${pkgs.gobject-introspection}/lib/girepository-1.0"
      install -Dm644 nix/session-env.sh "$out/share/windows-modern/session-env.sh"
      runHook postInstall
    '';
  };

  plymouth = pkgs.stdenvNoCC.mkDerivation {
    pname = "windows-modern-plymouth";
    version = themeVersion;
    src = materializedSrc;
    nativeBuildInputs = [ pythonEnv ];
    dontBuild = true;
    installPhase = ''
      runHook preInstall
      python3 scripts/theme/boot-frames.py "$out/share/plymouth/themes/windows-modern"
      runHook postInstall
    '';
  };

  buildPrivateAssets = { source, installFonts ? true, installCursors ? true, installSounds ? true }:
    assert lib.assertMsg (source != null)
      "windowsModern.privateAssets.source must point to ./native-assets or a local Windows 11 26H2 directory when privateAssets.enable = true.";
    pkgs.stdenvNoCC.mkDerivation {
      pname = "windows-modern-26h2-private-assets";
      version = themeVersion;
      src = materializedSrc;
      nativeBuildInputs = [ pythonEnv pkgs.icoutils pkgs.librsvg ];
      dontBuild = true;
      installPhase = ''
        runHook preInstall
        mkdir -p "$out/share/windows-modern" \
                 "$out/share/icons" \
                 "$out/share/wallpapers" \
                 "$out/share/fonts/windows-modern-26h2" \
                 "$out/share/sounds"

        if [ -f "${source}/core/manifest.json" ]; then
          mkdir -p "$out/share/windows-modern/native-assets/fonts"
          cp -f "${source}/core/manifest.json" "$out/share/windows-modern/native-assets/manifest.json"
          cp -r "${source}/core/icons" "$out/share/windows-modern/native-assets/icons"
          cp -r "${source}/core/icons-light" "$out/share/windows-modern/native-assets/icons-light"
          chmod -R u+w "$out/share/windows-modern/native-assets"

          cp -r "${source}/core/wallpapers/Windows-modern" "$out/share/wallpapers/Windows-modern"
          cp -r "${source}/core/wallpapers/Windows-modern-lock" "$out/share/wallpapers/Windows-modern-lock"
          ln -s ../../wallpapers "$out/share/windows-modern/native-assets/wallpapers"

          ${lib.optionalString installSounds ''
            for st in windows-modern windows-modern-light; do
              if [ -d "${source}/core/sounds/$st" ]; then
                cp -r "${source}/core/sounds/$st" "$out/share/sounds/$st"
              fi
            done
            ln -s ../../sounds "$out/share/windows-modern/native-assets/sounds"
          ''}

          ${lib.optionalString installFonts ''
            for f in "${source}/core/fonts/"*.ttf; do
              [ -f "$f" ] || continue
              base="$(basename "$f")"
              cp -f "$f" "$out/share/fonts/windows-modern-26h2/$base"
              ln -s "../../../fonts/windows-modern-26h2/$base" "$out/share/windows-modern/native-assets/fonts/$base"
            done
          ''}

          cp -r "${source}/shell-assets" "$out/share/windows-modern/shell-assets"
          chmod -R u+w "$out/share/windows-modern/shell-assets"
          python3 -I scripts/check-native-icon-import.py --check-light \
            "$out/share/windows-modern/native-assets" scripts/native-assets-map.json
          python3 -I scripts/check-native-wallpaper.py \
            "$out/share/windows-modern/native-assets" "$out/share/wallpapers/Windows-modern" Windows-modern
          python3 -I scripts/check-native-wallpaper.py \
            "$out/share/windows-modern/native-assets" "$out/share/wallpapers/Windows-modern-lock" Windows-modern-lock
          python3 -I scripts/import-shell-assets.py --verify "$out/share/windows-modern/shell-assets"
          ${lib.optionalString installCursors ''
            cp -r "${source}/cursors" "$TMPDIR/wm-cursors"
            chmod -R u+w "$TMPDIR/wm-cursors"
            python3 -I scripts/import-cursor-assets.py --repair-symlinks "$TMPDIR/wm-cursors"
            cp -r "$TMPDIR/wm-cursors/Windows-Modern-26H2" "$out/share/icons/Windows-Modern-26H2"
          ''}
        else
          python3 -I scripts/import-windows-assets.py "${source}" \
            --output "$out/share/windows-modern/native-assets"
          python3 -I scripts/check-native-icon-import.py --check-light \
            "$out/share/windows-modern/native-assets" scripts/native-assets-map.json
          python3 -I scripts/import-shell-assets.py "${source}" \
            --output "$out/share/windows-modern/shell-assets"
          ${lib.optionalString installCursors ''
            python3 -I scripts/import-cursor-assets.py "${source}" \
              --output "$TMPDIR/wm-cursors"
            cp -r "$TMPDIR/wm-cursors/Windows-Modern-26H2" "$out/share/icons/Windows-Modern-26H2"
          ''}
          cp -r "$out/share/windows-modern/native-assets/wallpapers/Windows-modern" "$out/share/wallpapers/Windows-modern"
          cp -r "$out/share/windows-modern/native-assets/wallpapers/Windows-modern-lock" "$out/share/wallpapers/Windows-modern-lock"
          ${lib.optionalString installFonts ''
            for f in "$out/share/windows-modern/native-assets/fonts/"*.ttf; do
              [ -f "$f" ] && cp -f "$f" "$out/share/fonts/windows-modern-26h2/"
            done
          ''}
          ${lib.optionalString installSounds ''
            for st in windows-modern windows-modern-light; do
              if [ -d "$out/share/windows-modern/native-assets/sounds/$st" ]; then
                cp -r "$out/share/windows-modern/native-assets/sounds/$st" "$out/share/sounds/$st"
              fi
            done
          ''}
        fi

        cp -r icons/windows-modern "$out/share/icons/windows-modern"
        chmod -R u+w "$out/share/icons/windows-modern"
        cp -r "$out/share/windows-modern/native-assets/icons/." "$out/share/icons/windows-modern/"

        cp -r icons/windows-modern-light "$out/share/icons/windows-modern-light"
        chmod -R u+w "$out/share/icons/windows-modern-light"
        cp -r "$out/share/windows-modern/native-assets/icons-light/." "$out/share/icons/windows-modern-light/"
        runHook postInstall
      '';
    };

  bundledAssets = repoRoot + "/native-assets";
  hasBundledAssets = builtins.pathExists (bundledAssets + "/core/manifest.json");

  applets = pkgs.symlinkJoin {
    name = "windows-modern-applets-${themeVersion}";
    paths = [ icontasks systemtray contextmenu roundedcorners ];
  };

  # A single complete package for profile installs and declarative modules.
  # The first path owns the merged, verified Windows icon trees.
  mkSuite = { privatePackages, includeRoundedCorners ? true }:
    pkgs.symlinkJoin {
      name = "windows-11-kde-theme-${themeVersion}";
      nativeBuildInputs = [ pkgs.makeWrapper ];
      paths = privatePackages ++ [
        cli theme icontasks systemtray contextmenu kvantum translations
      ] ++ lib.optional includeRoundedCorners roundedcorners;
      postBuild = ''
        wm="$out/share/windows-modern"
        # Limit the session search path to our plugins and the matching Kvantum
        # style; never export Qt's platform plugins or its dependency closure.
        plugins="$wm/qt-plugins"
        for relative in \
          plasma/applets/org.kde.windowsmodern.icontasks.so \
          plasma/applets/org.kde.windowsmodern.systemtray.so \
          plasma/containmentactions/org.kde.windowsmodern.contextmenu.so \
          ${lib.optionalString includeRoundedCorners "kwin/effects/plugins/kwin_effect_windowsmodern_corners.so"}; do
          [ -n "$relative" ] || continue
          test -s "$out/${qtPluginPrefix}/$relative"
          mkdir -p "$plugins/$(dirname "$relative")"
          ln -s "$(readlink -f "$out/${qtPluginPrefix}/$relative")" "$plugins/$relative"
        done
        mkdir -p "$plugins/styles"
        for style in "${kvantum}/${qtPluginPrefix}/styles/"*kvantum*.so; do
          [ -f "$style" ] || continue
          ln -s "$style" "$plugins/styles/$(basename "$style")"
        done
        printf '%s\n' \
          'plasmashell=${k.plasma-workspace}/bin/plasmashell' \
          'kwin_wayland=${k.kwin}/bin/kwin_wayland' \
          'qt_core=${lib.getLib k.qtbase}/lib/libQt6Core.so.6' > "$wm/nix-runtime"
        rm "$out/bin/windows-11-kde-theme"
        makeWrapper "${cli}/bin/windows-11-kde-theme" "$out/bin/windows-11-kde-theme" \
          --set WM_RUNTIME_SHARE "$out/share" \
          --prefix PATH : "$wm/runtime-bin"
      '';
    };

  windows-11-kde-theme =
    assert lib.assertMsg hasBundledAssets "The full Windows 11 theme requires bundled native-assets.";
    mkSuite {
      privatePackages = [ (buildPrivateAssets { source = bundledAssets; }) ];
    };

  suite = windows-11-kde-theme;
in
{
  inherit
    pythonEnv
    materializedSrc
    cli
    theme
    icontasks
    systemtray
    contextmenu
    roundedcorners
    applets
    kvantum
    translations
    plymouth
    windows-11-kde-theme
    suite
    mkSuite
    buildPrivateAssets;
  default = windows-11-kde-theme;
}
