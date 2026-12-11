#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Verify pre-bundled Windows 11 26H2 shell-assets and XCursor bundles, and repair ZIP-flattened cursor symlinks."""

import argparse
import hashlib
import json
import os
import shutil
from pathlib import Path, PurePosixPath

CURSOR_FORMAT = "windows-modern-cursor-assets-v1"
SHELL_FORMAT = "windows-modern-shell-assets-v1"
CURSOR_THEME = "Windows-Modern-26H2"
XCURSOR_MAGIC = b"Xcur"


def _sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def verify_shell_assets(root: Path) -> dict:
    root = root.expanduser().resolve(strict=True)
    manifest = json.loads((root / "manifest.json").read_text(encoding="utf-8"))
    if manifest.get("format") != SHELL_FORMAT:
        raise ValueError("unrecognized shell-assets manifest format")
    outputs = manifest.get("outputs")
    if not isinstance(outputs, dict) or not outputs:
        raise ValueError("incomplete shell-assets outputs")
    actual = {p.relative_to(root).as_posix() for p in root.rglob("*") if p.is_file() or p.is_symlink()}
    if actual != set(outputs) | {"manifest.json"}:
        raise ValueError("shell-assets file set changed")
    for rel, record in outputs.items():
        path = root / rel
        if path.is_symlink() or not path.resolve().is_relative_to(root) or not path.is_file():
            raise ValueError("invalid shell asset: " + rel)
        if _sha256(path.read_bytes()) != record.get("sha256"):
            raise ValueError("shell asset hash mismatch: " + rel)
    return manifest


def verify_cursor_assets(root: Path, *, allow_flattened: bool = False, repair: bool = False) -> dict:
    root = root.expanduser().resolve(strict=True)
    manifest = json.loads((root / "manifest.json").read_text(encoding="utf-8"))
    if manifest.get("format") != CURSOR_FORMAT:
        raise ValueError("Unsupported cursor asset manifest format")
    if manifest.get("theme") != CURSOR_THEME:
        raise ValueError("Unexpected cursor theme name")

    outputs = manifest.get("outputs", {})
    symlinks = manifest.get("symlinks", {})
    if not outputs or f"{CURSOR_THEME}/index.theme" not in outputs:
        raise ValueError("Incomplete cursor asset manifest")

    cursors_dir = (root / CURSOR_THEME / "cursors").resolve(strict=True)
    if repair:
        for stale in cursors_dir.glob(".wm-cursor-link-*"):
            stale.unlink(missing_ok=True)

    actual = {p.relative_to(root).as_posix() for p in root.rglob("*") if p.is_file() or p.is_symlink()}
    if actual != set(outputs) | set(symlinks) | {"manifest.json"}:
        raise ValueError("Cursor asset file list mismatch")

    for rel, info in sorted(outputs.items()):
        parts = PurePosixPath(rel).parts
        if PurePosixPath(rel).is_absolute() or ".." in parts or not parts:
            raise ValueError("Unsafe cursor output path: " + rel)
        path = root / rel
        if path.is_symlink() or not path.is_file() or not path.resolve().is_relative_to(root):
            raise ValueError("Invalid cursor output file: " + rel)
        content = path.read_bytes()
        if _sha256(content) != info.get("sha256"):
            raise ValueError("Cursor output hash mismatch: " + rel)
        if rel != f"{CURSOR_THEME}/index.theme" and (len(content) < 28 or content[:4] != XCURSOR_MAGIC):
            raise ValueError("Invalid Xcur binary: " + rel)

    for rel, target in sorted(symlinks.items()):
        parts = PurePosixPath(rel).parts
        if PurePosixPath(rel).is_absolute() or ".." in parts or "/" in target or target in ("", ".", ".."):
            raise ValueError("Unsafe cursor symlink: " + rel)
        resolved = (cursors_dir / target).resolve(strict=True)
        if resolved.parent != cursors_dir or resolved.is_symlink() or not resolved.is_file():
            raise ValueError("Broken or external cursor symlink: " + rel)
        link = root / rel
        if link.parent.resolve(strict=True) != cursors_dir:
            raise ValueError("Unsafe cursor symlink: " + rel)
        if link.is_symlink():
            if os.readlink(link) != target:
                raise ValueError("Changed cursor symlink: " + rel)
            continue
        if (allow_flattened or repair) and link.is_file():
            raw = link.read_bytes()
            expected_text = target.encode("utf-8")
            if raw in (expected_text, expected_text + b"\n", expected_text + b"\r\n") or raw == resolved.read_bytes():
                if repair:
                    tmp_link = cursors_dir / f".wm-cursor-link-{os.getpid()}-{link.name}"
                    tmp_link.unlink(missing_ok=True)
                    tmp_link.symlink_to(target)
                    tmp_link.replace(link)
                continue
        raise ValueError("Changed cursor symlink: " + rel)

    for required in ("left_ptr", "xterm", "watch", "context-menu"):
        if not (cursors_dir / required).exists():
            raise ValueError("Missing required XCursor entry: " + required)
    return manifest


def _has_tangent_border_curve(raw: bytes) -> bool:
    """Return True only when quadratic Bezier arcs touch the outer 0/2048 box (e.g. refresh ring)."""
    return (
        (b" 0Q" in raw or b"Q0 " in raw or b"M0 " in raw)
        and (b" 2048Q" in raw or b"Q2048 " in raw or b"M2048 " in raw)
    )


def _transform_theme_svg(raw: bytes, *, dark: bool) -> tuple[bytes, bool]:
    """Adapt a verified 26H2 SVG for dark/light XDG icon themes without mutating native-assets.

    1. Bakes theme-matching fallback ink (#fcfcfc for Dark windows-modern, #1e1e1e for Light
       windows-modern-light) into #current-color-scheme so non-KIconEngine renderers (Qt6
       QSvgIconEngine, AppletConfiguration ConfigView, GTK 3/4, Electron, QImageReader) never
       invert dark-on-dark or light-on-light, while KIconEngine still recolors FollowsColorScheme.
    2. Adds a 0.5px@24px (-44..2092) anti-aliasing margin ONLY on full-bleed circular arcs that
       touch both 0 and 2048 borders (such as view-refresh-symbolic), preserving 1:1 optical scale
       across all other symbolic icons.
    """
    if b"ColorScheme-Text" not in raw:
        return raw, False
    out = raw
    if _has_tangent_border_curve(raw):
        out = out.replace(
            b'viewBox="0 0 2048 2048"',
            b'viewBox="-44 -44 2136 2136"',
            1,
        )
    target_ink = b"#fcfcfc" if dark else b"#1e1e1e"
    out = out.replace(
        b".ColorScheme-Text {color:#232629;}",
        b".ColorScheme-Text {color:" + target_ink + b";}",
        1,
    )
    return out, True


def stage_icon_themes(
    dark_meta: Path,
    light_meta: Path,
    native_icons: Path,
    native_icons_light: Path,
    dst_dark: Path,
    dst_light: Path,
) -> tuple[int, int]:
    dark_meta = dark_meta.expanduser().resolve(strict=True)
    light_meta = light_meta.expanduser().resolve(strict=True)
    native_icons = native_icons.expanduser().resolve(strict=True)
    native_icons_light = native_icons_light.expanduser().resolve(strict=True)

    for dst, meta in ((dst_dark, dark_meta), (dst_light, light_meta)):
        if dst.exists() or dst.is_symlink():
            if dst.is_symlink() or dst.is_file():
                dst.unlink()
            else:
                shutil.rmtree(dst)
        dst.mkdir(parents=True, exist_ok=True)
        idx_dst = dst / "index.theme"
        shutil.copy2(meta / "index.theme", idx_dst)
        idx_dst.chmod(0o644)

    light_overrides: set[str] = set()
    for item in sorted(native_icons_light.rglob("*")):
        if not (item.is_file() or item.is_symlink()):
            continue
        rel = item.relative_to(native_icons_light).as_posix()
        light_overrides.add(rel)
        target = dst_light / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        if item.is_symlink():
            target.symlink_to(os.readlink(item))
        else:
            raw = item.read_bytes()
            transformed, _ = _transform_theme_svg(raw, dark=False)
            target.write_bytes(transformed)
            target.chmod(0o644)

    dark_count = 0
    light_count = len(light_overrides)
    for item in sorted(native_icons.rglob("*")):
        if not (item.is_file() or item.is_symlink()):
            continue
        rel = item.relative_to(native_icons).as_posix()
        dark_target = dst_dark / rel
        dark_target.parent.mkdir(parents=True, exist_ok=True)
        light_target = dst_light / rel
        if rel not in light_overrides:
            light_target.parent.mkdir(parents=True, exist_ok=True)

        if item.is_symlink():
            link_to = os.readlink(item)
            dark_target.symlink_to(link_to)
            dark_count += 1
            if rel not in light_overrides:
                light_target.symlink_to(link_to)
                light_count += 1
            continue

        raw = item.read_bytes()
        if item.suffix.lower() == ".svg":
            dark_bytes, is_symbolic = _transform_theme_svg(raw, dark=True)
            dark_target.write_bytes(dark_bytes)
            dark_target.chmod(0o644)
            dark_count += 1
            if rel not in light_overrides:
                if is_symbolic:
                    light_bytes, _ = _transform_theme_svg(raw, dark=False)
                    light_target.write_bytes(light_bytes)
                    light_target.chmod(0o644)
                else:
                    rel_link = os.path.relpath(dark_target, light_target.parent)
                    light_target.symlink_to(rel_link)
                light_count += 1
        else:
            shutil.copy2(item, dark_target)
            dark_target.chmod(0o644)
            dark_count += 1
            if rel not in light_overrides:
                rel_link = os.path.relpath(dark_target, light_target.parent)
                light_target.symlink_to(rel_link)
                light_count += 1

    return dark_count, light_count


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--verify-shell", type=Path, metavar="DIR")
    mode.add_argument("--verify-cursors", type=Path, metavar="DIR")
    mode.add_argument("--verify-cursors-source", type=Path, metavar="DIR")
    mode.add_argument("--repair-cursor-symlinks", type=Path, metavar="DIR")
    mode.add_argument(
        "--stage-icon-themes",
        nargs=6,
        type=Path,
        metavar=("DARK_META", "LIGHT_META", "NATIVE_ICONS", "NATIVE_ICONS_LIGHT", "DST_DARK", "DST_LIGHT"),
    )
    args = parser.parse_args()
    try:
        if args.verify_shell is not None:
            m = verify_shell_assets(args.verify_shell)
            print(f"Verified {len(m['outputs'])} bundled shell artwork files.")
        elif args.verify_cursors is not None:
            m = verify_cursor_assets(args.verify_cursors)
            print(f"Verified {len(m['outputs'])} bundled cursor files ({len(m.get('symlinks', {}))} aliases).")
        elif args.verify_cursors_source is not None:
            m = verify_cursor_assets(args.verify_cursors_source, allow_flattened=True)
            print(f"Verified {len(m['outputs'])} bundled cursor source files.")
        elif args.repair_cursor_symlinks is not None:
            m = verify_cursor_assets(args.repair_cursor_symlinks, repair=True)
            print(f"Verified and repaired {len(m['outputs'])} cursor files ({len(m.get('symlinks', {}))} aliases).")
        else:
            dark_n, light_n = stage_icon_themes(*args.stage_icon_themes)
            print(f"Staged icon themes: windows-modern ({dark_n} files), windows-modern-light ({light_n} files).")
    except (OSError, ValueError, KeyError, TypeError) as exc:
        parser.exit(1, f"Bundled asset verification failed: {exc}\n")


if __name__ == "__main__":
    main()
