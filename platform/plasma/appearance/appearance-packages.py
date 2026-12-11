#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Materialize one Windows Modern theme and its renderer compatibility outputs.

The historical dark source directory is the shared base, not a second
editable theme. Both Plasma renderer packages are materialized from it.
Installed KPackages and Store archives receive real files, never source symlinks.
"""
import argparse
import importlib.util
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from string import Template
import xml.etree.ElementTree as ET

ROOT = Path(__file__).absolute().parents[2]
PACKAGE = "org.kde.windowsmodern.dark"


def _load_module(module_name, path):
    target = Path(path).absolute()
    key = f"{module_name}:{target.as_posix()}"
    cached = sys.modules.get(key)
    if cached is not None:
        return cached
    spec = importlib.util.spec_from_file_location(key, target)
    if spec is None or spec.loader is None:
        raise ImportError(f"Unable to load module: {target}")
    module = importlib.util.module_from_spec(spec)
    sys.modules[key] = module
    try:
        spec.loader.exec_module(module)
    except Exception:
        sys.modules.pop(key, None)
        raise
    return module


# These existing light variants share their SVG geometry. Keep their
# original element IDs, palette and mode-specific paint/opacity exactly
# as before. This is packaging-time appearance separation, not a new
# Windows brush or dynamic-accent mapping.
LIGHT_ACCENT = {b"#4CC2FF": b"#0067C0"}
LIGHT_WIDGET_COLORS = {
    **{name: LIGHT_ACCENT for name in (
        "action-overlays", "actionbutton", "analog_meter", "clock",
        "containment-controls", "glowbar", "notes", "pager",
        "bar_meter_horizontal", "bar_meter_vertical", "busywidget", "button",
        "calendar", "checkmarks",
    )},
    "background": {b"#2C2C2C": b"#F9F9F9", b"#3F3F3F": b"#E5E5E5"},
    "branding": {b"#FFFFFF": b"#eceff4", **LIGHT_ACCENT},
    "menubaritem": {
        b"#FFFFFF": b"#31363b",
        b"#3D3D3D": b"#eff0f1", b"#2C2C2C": b"#eff0f1",
        b"#4A4A4A": b"#93cee9", b"#60CDFF": b"#3daee9",
    },
    "radiobutton": {b"#2C2C2C": b"#eff0f1", **LIGHT_ACCENT},
    "timer": {b"#3D3D3D": b"#dcdcdc"},
    "arrows": {},
    "scrollbar": {},
    "tabbar": {b"#2C2C2C": b"#eff0f1", **LIGHT_ACCENT},
    "margins-highlight": {b"#2C2C2C": b"#eff0f1"},
    "toolbar": {b"#3D3D3D": b"#fcfcfc"},
    "viewitem": {},
    "frame": {},
    "lineedit": LIGHT_ACCENT,
    "listitem": {b"#3D3D3D": b"#fcfcfc"},
    "tasks": {b"#3D3D3D": b"#e5e5e5", b"#858585": b"#727272", **LIGHT_ACCENT},
    "translucentbackground": {b"#2C2C2C": b"#F9F9F9", b"#3F3F3F": b"#E5E5E5"},
    "solid/widgets/background": {},
    "translucent/widgets/background": {b"#2C2C2C": b"#eff0f1"},
    "configuration-icons": {b"#2C2C2C": b"#eff0f1"},
    "line": {b"#2C2C2C": b"#eff0f1"},
    "plasmoidheading": {b"#2C2C2C": b"#eff0f1"},
    "solid/widgets/panel-background": {b"#ffffff": b"#000000"},
    "switch": {},
}
SVG_HEX_COLOR = re.compile(rb"#[0-9a-fA-F]{6}(?![0-9a-fA-F])")


# Preserve the original per-role fallback styles. The same dark literal
# can represent different light roles, so these are CSS role mappings,
# not global hex replacements or newly decoded Windows brush values.
LIGHT_PLAIN_ROLES = {
    b"Text": b"#31363b", b"Background": b"#eff0f1",
    b"ViewText": b"#31363b", b"ViewBackground": b"#fcfcfc",
    b"ViewHover": b"#3daee9", b"ViewFocus": b"#3daee9",
    b"ButtonText": b"#31363b", b"ButtonBackground": b"#eff0f1",
    b"ButtonHover": b"#3daee9", b"ButtonFocus": b"#3daee9",
}
LIGHT_GRADIENT_ROLES = {
    **LIGHT_PLAIN_ROLES, b"Highlight": b"#3daee9",
    b"ViewHover": b"#93cee9", b"ButtonHover": b"#93cee9",
}
LIGHT_GRADIENT_STOPS = {
    b"Background": b"#eff0f1", b"ViewBackground": b"#fcfcfc",
    b"ButtonBackground": b"#eff0f1",
}
LIGHT_MARGIN_ROLES = {
    b"Text": b"#7B7C7E", b"Background": b"#EFF0F1",
    b"Highlight": b"#3DAEE6",
    b"ViewText": b"#7B7C7E", b"ViewBackground": b"#FCFCFC",
    b"ViewHover": b"#3DAEE6", b"ViewFocus": b"#1E92FF",
    b"ButtonText": b"#7B7C7E", b"ButtonBackground": b"#EFF0F1",
    b"ButtonHover": b"#3DAEE6", b"ButtonFocus": b"#1E92FF",
}
LIGHT_VIEW_ROLES = {
    **LIGHT_MARGIN_ROLES, b"Text": b"#242424", b"Background": b"#fefefe",
    b"ViewText": b"#777777", b"ButtonBackground": b"#fefefe",
    b"ButtonFocus": b"#3DAEE6",
}
LIGHT_EDIT_ROLES = {
    **LIGHT_PLAIN_ROLES, b"Text": b"#333333", b"Background": b"#ffffff",
    b"ViewText": b"#333333", b"ViewHover": b"#888888", b"ViewFocus": b"#3476CF",
    b"ButtonText": b"#333333", b"ButtonBackground": b"#ffffff",
    b"ButtonHover": b"#888888", b"ButtonFocus": b"#3476CF",
}
LIGHT_TASK_ROLES = {
    **LIGHT_GRADIENT_ROLES, b"Text": b"#333333", b"ViewText": b"#333333",
    b"ButtonText": b"#333333",
}
LIGHT_SURFACE_ROLES = {
    b"Text": b"#1E1E1E", b"Background": b"#F9F9F9", b"Highlight": b"#0078D4",
    b"ViewText": b"#1E1E1E", b"ViewBackground": b"#FFFFFF",
    b"ViewHover": b"#E9E9E9", b"ViewFocus": b"#0078D4",
    b"ButtonText": b"#1E1E1E", b"ButtonBackground": b"#F3F3F3",
    b"ButtonHover": b"#E9E9E9", b"ButtonFocus": b"#0078D4",
}
LIGHT_TRANSLUCENT_ROLES = {
    **LIGHT_SURFACE_ROLES, b"Highlight": b"#0067C0",
    b"ViewFocus": b"#0067C0", b"ButtonFocus": b"#0067C0",
}
LIGHT_WIDGET_ROLES = {
    **{name: (LIGHT_GRADIENT_ROLES, LIGHT_GRADIENT_STOPS) for name in (
        "bar_meter_horizontal", "bar_meter_vertical", "busywidget", "button",
        "calendar", "checkmarks", "scrollbar", "toolbar",
    )},
    "arrows": (LIGHT_PLAIN_ROLES, {}),
    "tabbar": (LIGHT_PLAIN_ROLES, {}),
    "margins-highlight": (LIGHT_MARGIN_ROLES, {}),
    "viewitem": (LIGHT_VIEW_ROLES, {}),
    "frame": (LIGHT_GRADIENT_ROLES, LIGHT_GRADIENT_STOPS),
    "lineedit": (LIGHT_EDIT_ROLES, {}),
    "listitem": (LIGHT_PLAIN_ROLES, {}),
    "tasks": (LIGHT_TASK_ROLES, {}),
    "translucentbackground": (LIGHT_TRANSLUCENT_ROLES, LIGHT_TRANSLUCENT_ROLES),
    "solid/widgets/background": (LIGHT_SURFACE_ROLES, LIGHT_GRADIENT_STOPS),
    # The original translucent background contains two identical role tables.
    "translucent/widgets/background": (LIGHT_SURFACE_ROLES, {}, 2),
    "configuration-icons": (LIGHT_GRADIENT_ROLES, LIGHT_GRADIENT_STOPS),
    "line": (LIGHT_PLAIN_ROLES, {}),
    "solid/widgets/panel-background": (LIGHT_GRADIENT_ROLES, LIGHT_GRADIENT_STOPS),
    "switch": ({b"Text": b"#232629", b"Background": b"#eff0f1",
                b"Highlight": b"#5e81ac"}, {}),
}
# Preserve non-geometric paint differences without modifying XML structure.
# Require the reviewed number of occurrences so new states cannot silently
# inherit an unrelated opacity or fill change.
LIGHT_WIDGET_PAINT = {
    "frame": ((b"fill:#2C2C2C;", b"fill:currentColor;", 2),),
    "lineedit": ((b'opacity:0.04"', b'opacity:0.03"', 2),),
    "listitem": ((b'fill:#2C2C2C"', b'fill:currentColor"', 1),),
    "tasks": (
        (b'fill-opacity="0.059"', b'fill-opacity="0.502"', 2),
        (b'stroke="#FFFFFF" stroke-opacity="0.125"', b'stroke="#000000" stroke-opacity="0.090"', 2),
        (b'opacity="0.40"', b'opacity="0.80"', 1),
    ),
    "translucentbackground": ((b"(translucent dark)", b"(translucent light)", 1),),
    "solid/widgets/background": (
        (b'fill="#2C2C2C"', b'fill="#F3F3F3"', 16),
        (b'color="#2C2C2C"', b'color="#eff0f1"', 2),
    ),
    "solid/widgets/panel-background": (
        (b"color:#1C1C1C", b"color:#eff0f1", 4),
        (b"fill:#1C1C1C", b"fill:#F3F3F3", 3),
        (b"opacity:0.20;fill:url(#", b"opacity:0.10;fill:url(#", 2),
    ),
    "switch": (
        (b'opacity="0.55"', b'opacity="0.45"', 3),
        (b'opacity="0.79"', b'opacity="0.62"', 1),
    ),
}
SVG_COLOR_ROLE = re.compile(rb"(\.ColorScheme-([A-Za-z]+)\s*\{)([^{}]*)(\})")
CSS_COLOR = re.compile(rb"((?<![\w-])color\s*:\s*)#[0-9a-fA-F]{6}(?![0-9a-fA-F])")
CSS_STOP_COLOR = re.compile(rb"((?<![\w-])stop-color\s*:\s*)#[0-9a-fA-F]{6}(?![0-9a-fA-F])")


def apply_light_roles(data, relative, roles, stops, copies=1):
    seen = {}

    def replace_declaration(body, pattern, color, role):
        result, count = pattern.subn(lambda match: match[1] + color, body)
        if count != 1:
            raise ValueError(f"Expected one {role.decode('ascii')} color in {relative}")
        return result

    def substitute(match):
        start, role, body, end = match.groups()
        if role not in roles:
            return match[0]
        seen[role] = seen.get(role, 0) + 1
        if seen[role] > copies:
            raise ValueError(f"Duplicate CSS role in {relative}: {role.decode('ascii')}")
        body = replace_declaration(body, CSS_COLOR, roles[role], role)
        if role in stops:
            body = replace_declaration(body, CSS_STOP_COLOR, stops[role], role)
        return start + body + end

    result = SVG_COLOR_ROLE.sub(substitute, data)
    missing = [role.decode("ascii") for role in roles if seen.get(role, 0) != copies]
    if missing:
        raise ValueError(f"Missing shared SVG CSS role in {relative}: {', '.join(sorted(missing))}")
    return result


def apply_light_widget_colors(target):
    for name, colors in LIGHT_WIDGET_COLORS.items():
        relative = Path(name + ".svg") if "/" in name else Path("widgets") / (name + ".svg")
        path = target / relative
        seen = set()

        def substitute(match):
            value = match.group()
            if value in colors:
                seen.add(value)
            return colors.get(value, value)

        # Work on bytes and replace complete tokens in one pass. Do not
        # reserialize XML, change line endings or cascade color replacements.
        data = path.read_bytes()
        if name in LIGHT_WIDGET_ROLES:
            data = apply_light_roles(data, relative, *LIGHT_WIDGET_ROLES[name])
        result = SVG_HEX_COLOR.sub(substitute, data)
        if seen != colors.keys():
            missing = ", ".join(sorted(value.decode("ascii") for value in colors.keys() - seen))
            raise ValueError(f"Missing shared SVG color in {relative}: {missing}")
        for source, replacement, count in LIGHT_WIDGET_PAINT.get(name, ()):
            if result.count(source) != count:
                raise ValueError(f"Unexpected shared SVG paint count in {relative}: {source!r}")
            result = result.replace(source, replacement)
        path.write_bytes(result)


# Only reviewed accent-painted widget elements. Brand artwork and neutral
# state fills are intentionally excluded. The light conversion runs first
# so both generated modes have the same native palette-role bindings.
NATIVE_ACCENT_FILLS = {
    "action-overlays": 3, "actionbutton": 2, "analog_meter": 1,
    "clock": 4, "containment-controls": 12, "glowbar": 1,
    "notes": 1, "pager": 18, "bar_meter_horizontal": 9,
    "bar_meter_vertical": 9, "busywidget": 3, "button": 30,
    "calendar": 1, "checkmarks": 3, "radiobutton": 4,
    "tabbar": 10, "lineedit": 3, "tasks": 2,
    "slider": 0, "switch": 0,
}
# Shell indicator/focus widgets bind to DecorationFocus (ColorScheme-ButtonFocus),
# giving genuine Windows 11 26H2 AccentLight2 in dark mode and AccentDark1 in light mode,
# while filled selection surfaces (e.g. button) stay on ColorScheme-Highlight for text contrast.
FOCUS_ACCENT_WIDGETS = {
    "tasks", "tabbar", "lineedit", "busywidget",
    "bar_meter_horizontal", "bar_meter_vertical", "glowbar",
}
# All stops in these four accent paint servers share the native Highlight
# role. The analog meter and containment editor are KDE-only controls;
# their legacy teal companion paints have been retired, not replaced with
# guessed Windows accent shades. Keep the paint-server IDs and geometry.
NATIVE_ACCENT_GRADIENTS = {
    "analog_meter": {"linearGradient3857": 2},
    "containment-controls": {"linearGradient4303": 2, "linearGradient4291": 2},
    "glowbar": {"a": 3},
}
SCHEME_STYLESHEET = re.compile(
    rb'<style\b[^>]*\bid="current-color-scheme"[^>]*>[\s\S]*?</style>')
SVG_SHAPE = re.compile(rb'<(?:path|rect|circle|ellipse|g|polygon|polyline|line)\b[^>]*>')
CLASS_ATTRIBUTE = re.compile(rb'\bclass="([^"]*)"')
STYLE_ATTRIBUTE = re.compile(rb'\bstyle="([^"]*)"')
INLINE_COLOR = re.compile(rb'(?<![\w-])color\s*:\s*#[0-9a-fA-F]{6}\s*;?')


def native_accent_widget(data, accent, expected, fallback=None, role_name=b"Highlight"):
    """Replace explicit reviewed accent fills, not arbitrary matching colors."""
    class_token = b"ColorScheme-" + role_name
    literal_fill = re.compile(
        rb'(?<![\w-])(fill\s*:\s*|fill=")' + re.escape(accent)
        + rb'(?=[;"\s])', re.IGNORECASE)
    count = 0

    def shape(match):
        nonlocal count
        tag, changed = literal_fill.subn(lambda m: m[1] + b'currentColor', match[0])
        if not changed:
            return tag
        if changed != 1:
            raise ValueError("Ambiguous accent paint in SVG shape")
        count += changed

        def classes(m):
            roles = [part for part in m[1].split()
                     if not part.startswith(b'ColorScheme-')]
            return b'class="' + b' '.join(roles + [class_token]) + b'"'

        tag, had_class = CLASS_ATTRIBUTE.subn(classes, tag)
        if not had_class:
            tag = re.sub(rb'^<[\w-]+', lambda m: m[0] + b' class="' + class_token + b'"',
                         tag, count=1)
        # An inline color declaration would override KSVG's class color.
        tag = STYLE_ATTRIBUTE.sub(
            lambda m: b'style="' + INLINE_COLOR.sub(b'', m[1]) + b'"', tag)
        tag = re.sub(rb'\scolor="#[0-9a-fA-F]{6}"', b'', tag)
        return tag

    data = SVG_SHAPE.sub(shape, data)
    if count != expected:
        raise ValueError(f"Expected {expected} native accent fills, got {count}")

    fallback = fallback or accent
    rule = b'.' + class_token + b' { color:' + fallback + b'; }'

    def stylesheet(match):
        found = False

        def update(role):
            nonlocal found
            if role[2] != role_name:
                return role[0]
            found = True
            body, n = CSS_COLOR.subn(lambda m: m[1] + fallback, role[3])
            if n != 1:
                raise ValueError("Invalid highlight fallback declaration")
            return role[1] + body + role[4]

        result = SVG_COLOR_ROLE.sub(update, match[0])
        if not found:
            result = result.replace(b'</style>', b'\n' + rule + b'\n</style>')
        return result

    data, stylesheets = SCHEME_STYLESHEET.subn(stylesheet, data)
    if not stylesheets:
        style = b'<style id="current-color-scheme" type="text/css">' + rule + b'</style>'
        data, n = re.subn(rb'<defs(?:\s[^>]*)?>', lambda m: m[0] + style, data, count=1)
        if not n:
            data, n = re.subn(rb'<svg\b[^>]*>', lambda m: m[0] + b'<defs>' + style + b'</defs>',
                              data, count=1)
            if n != 1:
                raise ValueError("Missing SVG root")
    ET.fromstring(data)
    return data


def native_accent_gradients(data, accent, gradients, role_name=b"Highlight"):
    # Qt SVG resolves stop-color="currentColor" through its inherited
    # color stack. A class on <stop> alone is not enough: the stop parser
    # does not push the class's color. Scope the role on a normal SVG
    # group inside <defs>, without changing paint-server IDs or links.
    class_token = b"ColorScheme-" + role_name
    stop_color = re.compile(
        rb'(?<![\w-])(stop-color\s*:\s*|stop-color=")' + re.escape(accent)
        + rb'(?=[;"\s])', re.IGNORECASE)
    for gradient, expected in gradients.items():
        identifier = re.escape(gradient.encode("ascii"))
        pattern = re.compile(rb'<linearGradient\b(?=[^>]*\bid="' + identifier
                             + rb'")[^>]*>[\s\S]*?</linearGradient>')

        def bind(match):
            paint, count = stop_color.subn(lambda m: m[1] + b'currentColor', match[0])
            if count != expected:
                raise ValueError(f"Unexpected accent stops in {gradient}: {count}")
            return b'<g class="' + class_token + b'">' + paint + b'</g>'

        data, count = pattern.subn(bind, data)
        if count != 1:
            raise ValueError(f"Missing or duplicate gradient {gradient}")
    ET.fromstring(data)
    return data


def apply_native_accent_roles(root, target, mode):
    accent = load_palette(root, mode)["accent"].encode("ascii")
    # Existing source accent literals are fixed inputs, not the runtime choice.
    source_accent = b"#4CC2FF" if mode == "dark" else b"#0067C0"
    for name, count in NATIVE_ACCENT_FILLS.items():
        role_name = b"ButtonFocus" if name in FOCUS_ACCENT_WIDGETS else b"Highlight"
        path = target / "widgets" / (name + ".svg")
        data = native_accent_widget(path.read_bytes(), source_accent, count, accent, role_name)
        if name in NATIVE_ACCENT_GRADIENTS:
            data = native_accent_gradients(data, source_accent, NATIVE_ACCENT_GRADIENTS[name], role_name)
        path.write_bytes(data)


def desktoptheme(root, destination, mode):
    source = root / "plasma/desktoptheme"
    target = destination / ("Windows-modern-" + mode)
    shutil.copytree(source / "Windows-modern-dark", target)
    if mode == "light":
        # Never read an old light source directory, even if an incremental
        # checkout left one on disk. Generate only from the shared source.
        apply_light_widget_colors(target)
        metadata = target / "metadata.desktop"
        data = metadata.read_bytes()
        metadata.write_bytes(data.replace(b"Windows-modern-dark", b"Windows-modern-light")
                             .replace(b"Name=Windows 11 Dark", b"Name=Windows 11 Light")
                             .replace(b"Windows 11 26H2 Dark desktop theme",
                                      b"Windows 11 26H2 Light desktop theme")
                             .replace(b"intensity=1.0\nsaturation=1.05",
                                      b"intensity=1.0\nsaturation=1.02"))
        metadata_json = target / "metadata.json"
        if metadata_json.is_file():
            meta_obj = json.loads(metadata_json.read_text(encoding="utf-8"))
            kp = meta_obj.get("KPlugin", {})
            kp["Id"] = "Windows-modern-light"
            light_names = {
                "Name": "Windows 11 Light",
                "Name[de]": "Windows 11 Hell",
                "Name[es]": "Windows 11 Claro",
                "Name[fr]": "Windows 11 Clair",
                "Name[it]": "Windows 11 Chiaro",
                "Name[ja]": "Windows 11 ライト",
                "Name[ko]": "Windows 11 라이트",
                "Name[pt_BR]": "Windows 11 Claro",
                "Name[ru]": "Windows 11 Светлая",
                "Name[zh_CN]": "Windows 11 浅色",
                "Name[zh_TW]": "Windows 11 淺色",
                "Description": "Windows 11 26H2 Light desktop theme for KDE Plasma 6.",
                "Description[de]": "Windows 11 26H2 Helles Desktop-Design für KDE Plasma 6.",
                "Description[es]": "Tema de escritorio claro Windows 11 26H2 para KDE Plasma 6.",
                "Description[fr]": "Thème de bureau clair Windows 11 26H2 pour KDE Plasma 6.",
                "Description[it]": "Tema desktop chiaro Windows 11 26H2 per KDE Plasma 6.",
                "Description[ja]": "KDE Plasma 6 向け Windows 11 26H2 ライト デスクトップ テーマ。",
                "Description[ko]": "KDE Plasma 6용 Windows 11 26H2 라이트 바탕 화면 테마입니다.",
                "Description[pt_BR]": "Tema da área de trabalho claro do Windows 11 26H2 para KDE Plasma 6.",
                "Description[ru]": "Светлая тема рабочего стола Windows 11 26H2 для KDE Plasma 6.",
                "Description[zh_CN]": "适用于 KDE Plasma 6 的 Windows 11 26H2 浅色桌面主题。",
                "Description[zh_TW]": "適用於 KDE Plasma 6 的 Windows 11 26H2 淺色桌面主題。",
            }
            kp.update(light_names)
            metadata_json.write_text(json.dumps(meta_obj, indent=4, ensure_ascii=False) + "\n", encoding="utf-8")
        plasmarc = target / "plasmarc"
        if plasmarc.is_file():
            plasmarc.write_bytes(
                plasmarc.read_bytes().replace(
                    b"intensity=1.0\nsaturation=1.05",
                    b"intensity=1.0\nsaturation=1.02",
                )
            )
        generators = root / "scripts/theme"
        # Use the existing material generators, including their validation
        # of the frame IDs and masks. Do not duplicate their geometry.
        for name in ("popup-frames.py", "panel-frames.py"):
            write_frames = _load_module(f"windows_modern_{name[:-3]}", generators / name).write_frames
            write_frames(target, mode)
    apply_native_accent_roles(root, target, mode)
    return target


def aurorae(root, destination, mode):
    shared = root / "aurorae/windows-modern-dark-aurorae"
    target = destination / f"windows-modern-{mode}-aurorae"
    shutil.copytree(shared, target)
    if mode == "dark":
        return target

    # The caption geometry and all states share one source. Keep the
    # close-button warning colors and state opacities unchanged. The
    # maximize button also shares the same crisp-edge hint in both modes.
    for name in ("alldesktops", "close", "excludefromcapture", "help",
                 "keepabove", "keepbelow", "maximize", "minimize", "restore", "shade"):
        # Some KDE-specific buttons keep their original background
        # literal in both modes. Only the four native caption controls
        # use the mode-specific background substitution.
        colors = {b"#ffffff": b"#1E1E1E"}
        if name in ("close", "maximize", "minimize", "restore"):
            colors[b"#202020"] = b"#F9F9F9"
        path = target / (name + ".svg")
        data = path.read_bytes()
        if b"#ffffff" not in data:
            raise ValueError(f"Missing shared caption foreground: {path}")
        rendered = SVG_HEX_COLOR.sub(lambda match: colors.get(match[0], match[0]), data)
        if name == "close":
            # Red close-hover surfaces retain white ink in light mode.
            hover_groups = re.compile(rb'<g id="hover(?:-inactive)?-center">.*?</g>', re.S)
            originals = hover_groups.findall(data)
            if len(originals) != 2:
                raise ValueError(f"Unexpected close hover state groups: {path}")
            originals = iter(originals)
            rendered = hover_groups.sub(lambda _match: next(originals), rendered)
        path.write_bytes(rendered)

    # Reuse the window material generator rather than substituting the
    # border, shadow or active/inactive frame colors heuristically.
    render = _load_module("windows_modern_window_frames", root / "scripts/theme/window-frames.py").render
    (target / "decoration.svg").write_text(render(mode), encoding="utf-8")
    for name in ("metadata.desktop", "metadata.json"):
        path = target / name
        data = path.read_bytes()
        path.write_bytes(data.replace(b"Windows 11 Dark", b"Windows 11 Light")
                         .replace(b"windows-modern-dark-aurorae", b"windows-modern-light-aurorae"))

    rc = target / "windows-modern-dark-auroraerc"
    data = rc.read_bytes()
    for dark, light in (
        (b"ActiveTextColor=255,255,255,255", b"ActiveTextColor=30,30,30,255"),
        (b"InactiveTextColor=255,255,255,128", b"InactiveTextColor=30,30,30,128"),
    ):
        if data.count(dark) != 1:
            raise ValueError(f"Unexpected shared caption text color: {rc}")
        data = data.replace(dark, light)
    rc.unlink()
    (target / "windows-modern-light-auroraerc").write_bytes(data)
    return target


def lookfeel(root, destination):
    base = root / "plasma/look-and-feel" / PACKAGE
    target = destination / PACKAGE
    # Old checkouts may still contain ignored, generated PLM files. Do not
    # deploy them, and do not delete files from the developer's checkout.
    def ignore_retired(directory, names):
        directory = Path(directory)
        if directory == base:
            return {name for name in names if name == "patches"}
        if directory == base / "contents":
            return {name for name in names if name == "lockscreen"}
        return set()

    shutil.copytree(base, target, ignore=ignore_retired)
    # Preserve the historic global-theme ID for existing configuration and upgrades.
    meta_path = target / "metadata.json"
    meta = json.loads(meta_path.read_text(encoding="utf-8"))
    plugin = meta["KPlugin"]
    plugin["Name"] = "Windows 11"
    plugin["Description"] = "A complete Windows 11-inspired global theme for KDE Plasma 6, based on Windows 11 26H2, with integrated light and dark modes."
    meta_path.write_text(json.dumps(meta, ensure_ascii=False, indent=4) + "\n", encoding="utf-8")
    scripts = target / "contents/scripts"
    scripts.mkdir()
    for name in ("switch-mode.sh", "sync-accent.py", "accent-algorithms.py",
                 "accent-renderers.py", "appearance-host.py", "accent-control.py",
                 "wallpaper-icc.py", "window-frames.py", "theme-files.py", "palette.json"):
        shutil.copy2(root / "scripts/theme" / name, scripts / name)
    shutil.copy2(root / "color-schemes/WindowsModern.colors.in", scripts)
    selectors = scripts / "popup-selectors"
    sibling_desktop = destination.parent / "desktoptheme"
    if (sibling_desktop / "Windows-modern-dark/dialogs/background.svg").is_file() and (
            sibling_desktop / "Windows-modern-light/dialogs/background.svg").is_file():
        for theme_mode in ("dark", "light"):
            theme_name = "Windows-modern-" + theme_mode
            for variant in ("", "translucent", "solid"):
                for role in ("dialogs/background.svg", "widgets/panel-background.svg", "widgets/tooltip.svg"):
                    dst = selectors / theme_name / variant / role
                    dst.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(sibling_desktop / theme_name / variant / role, dst)
    else:
        import tempfile
        with tempfile.TemporaryDirectory() as tmp_dt:
            tmp_dt_path = Path(tmp_dt)
            for theme_mode in ("dark", "light"):
                desktoptheme(root, tmp_dt_path, theme_mode)
                theme_name = "Windows-modern-" + theme_mode
                for variant in ("", "translucent", "solid"):
                    for role in ("dialogs/background.svg", "widgets/panel-background.svg", "widgets/tooltip.svg"):
                        dst = selectors / theme_name / variant / role
                        dst.parent.mkdir(parents=True, exist_ok=True)
                        shutil.copy2(tmp_dt_path / theme_name / variant / role, dst)
    for fresh_path in (target / "metadata.json", target / "metadata.desktop",
                       *(target / "contents/previews").glob("*")):
        if fresh_path.is_file():
            os.utime(fresh_path, None)
    return target


# KDE and Kvantum share fixed palette roles where their semantics agree.
# Keep renderer-specific surface and state roles distinct, even if their
# current values happen to be identical.
def load_palette(root, mode):
    """Read the common fixed-color roles; do not modify the user's accent."""
    palette = json.loads((root / "scripts/theme/palette.json").read_text(encoding="utf-8"))
    return palette[mode]


def render_color_scheme(root, mode):
    source = root / "color-schemes/WindowsModern.colors.in"
    render = _load_module("windows_modern_accent_renderers", root / "scripts/theme/accent-renderers.py").render_scheme
    return render(source.read_text(encoding="utf-8"), load_palette(root, mode), mode)


def color_schemes(root, destination):
    destination.mkdir(parents=True, exist_ok=True)
    for mode in ("dark", "light"):
        name = "WindowsModern" + mode.capitalize() + ".colors"
        (destination / name).write_text(render_color_scheme(root, mode), encoding="utf-8")


def render_kvantum_config(root, mode):
    source = root / "Kvantum/Windows-modern/Windows-modern.kvconfig.in"
    return Template(source.read_text(encoding="utf-8")).substitute(load_palette(root, mode))


# The common SVG contains only geometry and mode-independent paint.
# These roles retain the previously reviewed mode-specific fills and state
# opacities, including transparent light indicator cutouts and the opaque
# dark glyph backing. Shared config roles (accent, text, window, button
# and disabled text) come from palette.json.
KVANTUM_SVG_PAINT = {
    "dark": {
        "control_surface": "#2C2C2C",
        "contrast_ink": "#FFFFFF",
        "splitter_ink": "#5A5A5A",
        "splitter_focus_ink": "#3F3F3F",
        "slider_track": "#6E6E6E",
        "muted_surface": "#3F3F3F",
        "header_hover_surface": "#2C2C2C",
        "glyph_ink": "#FFFFFF",
        "popup_surface": "#242424",
        "popup_surface_opacity": ".55",
        "menuitem_hover_opacity": ".065",
        "menuitem_press_opacity": ".042",
        "dock_focus_surface": "#3F3F3F",
        "frame_border": "#FFFFFF",
        "indicator_hover_surface": "#FFFFFF",
        "popup_border": "#FFFFFF",
        "popup_border_opacity": ".09",
        "dock_border": "#FFFFFF",
        "checked_backing": "#FFFFFF",
        "slider_outline": "none",
        "dial_major_opacity": ".8",
        "dial_minor_opacity": ".35",
        "frame_border_opacity": ".15",
        "dock_border_opacity": ".15",
        "selection_press_opacity": ".32",
        "selection_toggle_opacity": ".24",
        "selection_focus_opacity": ".1",
    },
    "light": {
        "control_surface": "#FFFFFF",
        "contrast_ink": "#000000",
        "splitter_ink": "#1E1E1E",
        "splitter_focus_ink": "#1E1E1E",
        "slider_track": "#8B8B8B",
        "muted_surface": "#E5E5E5",
        "header_hover_surface": "#E9E9E9",
        "glyph_ink": "#444444",
        "popup_surface": "#FFFFFF",
        "popup_surface_opacity": ".5",
        "menuitem_hover_opacity": ".04",
        "menuitem_press_opacity": ".025",
        "dock_focus_surface": "#FFFFFF",
        "frame_border": "#E5E5E5",
        "indicator_hover_surface": "#F9F9F9",
        "popup_border": "#000000",
        "popup_border_opacity": ".094",
        "dock_border": "#A0A0A0",
        "checked_backing": "none",
        "slider_outline": "#D5D5D5",
        "dial_major_opacity": "1",
        "dial_minor_opacity": "1",
        "frame_border_opacity": "1",
        "dock_border_opacity": "1",
        "selection_press_opacity": "1",
        "selection_toggle_opacity": ".9",
        "selection_focus_opacity": ".07",
    },
}


def render_kvantum_svg(root, mode):
    source = root / "Kvantum/Windows-modern/Windows-modern.svg.in"
    values = {**load_palette(root, mode), **KVANTUM_SVG_PAINT[mode]}
    svg = Template(source.read_text(encoding="utf-8")).substitute(values)
    # Preserve the atlas markup and attribute order for window-frames.py.
    # Parsing here rejects broken generated SVG before installation.
    ET.fromstring(svg)
    return svg


def kvantum(root, destination):
    target = destination / "Windows-modern"
    target.mkdir(parents=True)
    binding_builder = _load_module(
        "windows_modern_accent_renderers", root / "scripts/theme/accent-renderers.py").make_bindings
    source = root / "Kvantum/Windows-modern"
    manifest = {}
    for mode, name in (("light", "Windows-modern"), ("dark", "Windows-modernDark")):
        values = {**load_palette(root, mode), **KVANTUM_SVG_PAINT[mode]}
        files = {}
        for extension, render in ((".kvconfig", render_kvantum_config),
                                  (".svg", render_kvantum_svg)):
            filename = name + extension
            template = (source / ("Windows-modern" + extension + ".in")).read_text(encoding="utf-8")
            data = render(root, mode)
            (target / filename).write_text(data, encoding="utf-8")
            files[filename] = binding_builder(template, data, values)
        manifest[mode] = {"defaults": {role: values[role] for role in
                          ("accent", "accent_link", "selection_background", "highlight_text",
                           "selected_item_text", "checked_backing", "button_accent_text")},
                          "files": files}
    (target / "accent-bindings.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return target


def materialize(root, output, component="runtime"):
    output = output.resolve()
    if any(output.is_relative_to((root / source).resolve()) for source in
           ("platform/plasma/appearance/atlas", "plasma/desktoptheme",
            "plasma/look-and-feel", "aurorae", "Kvantum", "color-schemes")):
        raise ValueError("Stage appearance packages outside their source directories")
    output.mkdir(parents=True, exist_ok=True)
    if component in ("runtime", "themes"):
        desktop = output / "desktoptheme"
        decorations = output / "aurorae"
        desktop.mkdir()
        decorations.mkdir()
        for mode in ("dark", "light"):
            desktoptheme(root, desktop, mode)
            aurorae(root, decorations, mode)
        kvantum(root, output / "Kvantum")
        color_schemes(root, output / "color-schemes")
        if component == "runtime":
            global_theme = output / "look-and-feel"
            global_theme.mkdir()
            lookfeel(root, global_theme)
    elif component == "color-schemes":
        color_schemes(root, output)
    elif component == "desktopthemes":
        for mode in ("dark", "light"):
            desktoptheme(root, output, mode)
    elif component == "lookfeel":
        lookfeel(root, output)
    elif component.startswith("desktoptheme-"):
        desktoptheme(root, output, component.removeprefix("desktoptheme-"))
    elif component.startswith("aurorae-"):
        aurorae(root, output, component.removeprefix("aurorae-"))
    else:
        raise ValueError("Unknown appearance component: " + component)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--component", default="runtime",
                        choices=("runtime", "themes", "desktopthemes", "lookfeel", "color-schemes",
                                 "desktoptheme-dark", "desktoptheme-light",
                                 "aurorae-dark", "aurorae-light"))
    args = parser.parse_args()
    # All renderer components may consume generated-only native inputs.
    if (ROOT / "core/source-map.json").is_file():
        subprocess.run([sys.executable, "-I", str(ROOT / "scripts/materialize-modules.py"),
                        "--prepare"], check=True)
    materialize(ROOT, args.output, args.component)
