#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Verify pre-bundled Windows 11 26H2 shell-assets and XCursor bundles, and repair ZIP-flattened cursor symlinks."""

import argparse
import hashlib
import json
import os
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


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--verify-shell", type=Path, metavar="DIR")
    mode.add_argument("--verify-cursors", type=Path, metavar="DIR")
    mode.add_argument("--verify-cursors-source", type=Path, metavar="DIR")
    mode.add_argument("--repair-cursor-symlinks", type=Path, metavar="DIR")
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
        else:
            m = verify_cursor_assets(args.repair_cursor_symlinks, repair=True)
            print(f"Verified and repaired {len(m['outputs'])} cursor files ({len(m.get('symlinks', {}))} aliases).")
    except (OSError, ValueError, KeyError, TypeError) as exc:
        parser.exit(1, f"Bundled asset verification failed: {exc}\n")


if __name__ == "__main__":
    main()
