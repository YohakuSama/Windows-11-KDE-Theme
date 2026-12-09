#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Deterministic upstream source tarball builder and native-distro metadata verifier."""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import io
import os
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess
import sys
import tarfile

HERE = Path(__file__).resolve().parent
REPO_ROOT = HERE.parent if HERE.name in ("scripts", "packaging") else HERE

TARBALL_EXCLUDES = (
    "26H2",
    "tests",
    ".github",
    "plans",
    "AGENTS.md",
    "CLAUDE.md",
    "docs/screenshots",
    "docs/icon-pack",
    "third_party",
    "distro/arch/PKGBUILD",
    "distro/arch/.SRCINFO",
)

FIXED_MTIME = 1700000000


def _load_distro_map():
    for candidate in (HERE / "distro-map.py", REPO_ROOT / "packaging/distro-map.py", REPO_ROOT / "scripts/distro-map.py"):
        if candidate.is_file():
            spec = importlib.util.spec_from_file_location("wm_distro_map", candidate)
            if spec and spec.loader:
                mod = importlib.util.module_from_spec(spec)
                spec.loader.exec_module(mod)
                return mod
    raise RuntimeError("Could not locate distro-map.py")


DISTRO_MAP = _load_distro_map()


def _excluded(rel_posix: str) -> bool:
    p = PurePosixPath(rel_posix)
    if not p.parts:
        return True
    if len(p.parts) == 1 and re.fullmatch(r"View-.*\.png", rel_posix):
        return True
    if p.parts[0] == "plasma" and "tests" in p.parts[1:-1]:
        return True
    if any(part in (".git", "__pycache__", "wm-build", "dist") for part in p.parts):
        return True
    return any(rel_posix == ex or rel_posix.startswith(ex + "/") for ex in TARBALL_EXCLUDES)


def tracked_source_paths(root: Path) -> list[str]:
    raw = subprocess.check_output(["git", "-C", str(root), "ls-files", "-z"])
    paths = sorted({os.fsdecode(entry) for entry in raw.split(b"\0") if entry})
    result = []
    for rel in paths:
        if _excluded(rel):
            continue
        full = root / rel
        if not os.path.lexists(full):
            continue
        st = full.lstat()
        if stat.S_ISDIR(st.st_mode):
            continue
        result.append(rel)
    return result


def write_deterministic_tarball(root: Path, version: str, out_stream) -> str:
    prefix = f"{DISTRO_MAP.PACKAGE_NAME}-{version}"
    paths = tracked_source_paths(root)
    if not paths:
        raise RuntimeError("No tracked source files found for tarball")

    hasher = hashlib.sha256()

    class HashingWriter:
        def __init__(self, target):
            self._target = target
            self._pos = 0

        def write(self, data: bytes) -> int:
            hasher.update(data)
            self._pos += len(data)
            if self._target is not None:
                return self._target.write(data)
            return len(data)

        def tell(self) -> int:
            return self._pos

        def flush(self) -> None:
            if self._target is not None:
                self._target.flush()

    sink = HashingWriter(out_stream)
    # Deterministic content-addressed aliases for immutable native icon/audio
    # data. Git stores identical blobs once; the uncompressed tar should too.
    asset_members: dict[tuple[int, int, bytes], str] = {}
    asset_inodes: dict[tuple[int, int, int], str] = {}
    with tarfile.open(mode="w:", fileobj=sink, format=tarfile.PAX_FORMAT) as tf:
        for rel in paths:
            full = root / rel
            st = full.lstat()
            info = tarfile.TarInfo(name=f"{prefix}/{rel}")
            info.uid = 0
            info.gid = 0
            info.uname = "root"
            info.gname = "root"
            info.mtime = FIXED_MTIME
            info.pax_headers = {}

            if stat.S_ISLNK(st.st_mode):
                info.type = tarfile.SYMTYPE
                info.mode = 0o777
                info.size = 0
                info.linkname = os.readlink(full)
                tf.addfile(info)
            elif stat.S_ISREG(st.st_mode):
                info.type = tarfile.REGTYPE
                info.mode = 0o755 if (st.st_mode & stat.S_IXUSR) else 0o644
                if rel.startswith(("native-assets/core/icons/", "native-assets/core/icons-light/",
                                   "native-assets/core/sounds/")):
                    ino_key = (info.mode, st.st_dev, st.st_ino)
                    original = asset_inodes.get(ino_key)
                    if original is not None:
                        info.type = tarfile.LNKTYPE
                        info.linkname = original
                        info.size = 0
                        tf.addfile(info)
                        continue
                    data = full.read_bytes()
                    key = (info.mode, len(data), hashlib.sha256(data).digest())
                    original = asset_members.setdefault(key, info.name)
                    asset_inodes[ino_key] = original
                    if original != info.name:
                        info.type = tarfile.LNKTYPE
                        info.linkname = original
                        info.size = 0
                        tf.addfile(info)
                        continue
                    info.size = len(data)
                    tf.addfile(info, io.BytesIO(data))
                    continue
                info.size = st.st_size
                with open(full, "rb") as fp:
                    tf.addfile(info, fp)
            else:
                raise RuntimeError(f"Unsupported tracked file type in source tarball: {rel}")
    sink.flush()
    return hasher.hexdigest()


def compute_tarball_sha256(root: Path, version: str) -> str:
    return write_deterministic_tarball(root, version, None)


def _parse_pkgbuild_array(text: str, key: str) -> list[str]:
    m = re.search(rf"^{key}=\((.*?)\)", text, flags=re.MULTILINE | re.DOTALL)
    if not m:
        return []
    body = re.sub(r"#[^\n]*", "", m.group(1))
    items = []
    for tok in re.findall(r"'([^']*)'|\"([^\"]*)\"|([^\s'\"]+)", body):
        val = tok[0] or tok[1] or tok[2]
        if val:
            items.append(val)
    return items


def _parse_pkgbuild_scalar(text: str, key: str) -> str:
    m = re.search(rf"^{key}=([^\n#]+)", text, flags=re.MULTILINE)
    if not m:
        return ""
    val = m.group(1).strip()
    if len(val) >= 2 and val[0] == val[-1] and val[0] in ("'", '"'):
        val = val[1:-1]
    return val


def render_srcinfo(pkgbuild_text: str) -> str:
    pkgname = _parse_pkgbuild_scalar(pkgbuild_text, "pkgname")
    pkgver = _parse_pkgbuild_scalar(pkgbuild_text, "pkgver")
    pkgrel = _parse_pkgbuild_scalar(pkgbuild_text, "pkgrel")
    pkgdesc = _parse_pkgbuild_scalar(pkgbuild_text, "pkgdesc")
    url = _parse_pkgbuild_scalar(pkgbuild_text, "url")
    install_file = _parse_pkgbuild_scalar(pkgbuild_text, "install")

    lines = [
        f"pkgbase = {pkgname}",
        f"\tpkgdesc = {pkgdesc}",
        f"\tpkgver = {pkgver}",
        f"\tpkgrel = {pkgrel}",
        f"\turl = {url}",
    ]
    if install_file:
        lines.append(f"\tinstall = {install_file}")
    for arch in _parse_pkgbuild_array(pkgbuild_text, "arch"):
        lines.append(f"\tarch = {arch}")
    for lic in _parse_pkgbuild_array(pkgbuild_text, "license"):
        lines.append(f"\tlicense = {lic}")
    for dep in _parse_pkgbuild_array(pkgbuild_text, "makedepends"):
        lines.append(f"\tmakedepends = {dep}")
    for dep in _parse_pkgbuild_array(pkgbuild_text, "depends"):
        lines.append(f"\tdepends = {dep}")
    for dep in _parse_pkgbuild_array(pkgbuild_text, "optdepends"):
        lines.append(f"\toptdepends = {dep}")
    for prov in _parse_pkgbuild_array(pkgbuild_text, "provides"):
        lines.append(f"\tprovides = {prov}")
    for conf in _parse_pkgbuild_array(pkgbuild_text, "conflicts"):
        lines.append(f"\tconflicts = {conf}")
    for src in _parse_pkgbuild_array(pkgbuild_text, "source"):
        src_expanded = (
            src.replace("${pkgname}", pkgname)
            .replace("$pkgname", pkgname)
            .replace("${pkgver}", pkgver)
            .replace("$pkgver", pkgver)
            .replace("${url}", url)
            .replace("$url", url)
        )
        lines.append(f"\tsource = {src_expanded}")
    for csum in _parse_pkgbuild_array(pkgbuild_text, "sha256sums"):
        lines.append(f"\tsha256sums = {csum}")
    lines.append("")
    lines.append(f"pkgname = {pkgname}")
    return "\n".join(lines) + "\n"


def sync_distro_files(root: Path) -> str:
    version = DISTRO_MAP.resolve_version(root)
    # The spec and debian/changelog are included in the source archive; write
    # their version before hashing so PKGBUILD/.SRCINFO describe final bytes.
    spec_path = root / "distro/rpm/windows-11-kde-theme.spec"
    if spec_path.is_file():
        stext = spec_path.read_text(encoding="utf-8")
        stext = re.sub(r"^Version:\s+.*$", f"Version:        {version}", stext, count=1, flags=re.MULTILINE)
        spec_path.write_text(stext, encoding="utf-8")

    deb_changelog = root / "debian/changelog"
    if deb_changelog.is_file():
        dtext = deb_changelog.read_text(encoding="utf-8")
        dtext = re.sub(
            rf"^({re.escape(DISTRO_MAP.PACKAGE_NAME)}\s+\()[^)-]+(-[^)]+\))",
            rf"\g<1>{version}\g<2>",
            dtext,
            count=1,
        )
        deb_changelog.write_text(dtext, encoding="utf-8")

    digest = compute_tarball_sha256(root, version)

    pkgbuild_path = root / "distro/arch/PKGBUILD"
    if pkgbuild_path.is_file():
        text = pkgbuild_path.read_text(encoding="utf-8")
        text = re.sub(r"^pkgver=.*$", f"pkgver={version}", text, count=1, flags=re.MULTILINE)
        text = re.sub(r"^sha256sums=\([^)]*\)", f"sha256sums=('{digest}')", text, count=1, flags=re.MULTILINE)
        pkgbuild_path.write_text(text, encoding="utf-8")
        (root / "distro/arch/.SRCINFO").write_text(render_srcinfo(text), encoding="utf-8")

    return digest


def check_distro_files(root: Path) -> list[str]:
    errors: list[str] = []
    version = DISTRO_MAP.resolve_version(root)
    digest = compute_tarball_sha256(root, version)

    pkgbuild_path = root / "distro/arch/PKGBUILD"
    srcinfo_path = root / "distro/arch/.SRCINFO"
    if not pkgbuild_path.is_file():
        errors.append("Missing distro/arch/PKGBUILD")
    else:
        ptext = pkgbuild_path.read_text(encoding="utf-8")
        if _parse_pkgbuild_scalar(ptext, "pkgname") != DISTRO_MAP.PACKAGE_NAME:
            errors.append("PKGBUILD pkgname != windows-11-kde-theme")
        if _parse_pkgbuild_scalar(ptext, "pkgver") != version:
            errors.append(f"PKGBUILD pkgver mismatch: expected {version}")
        sums = _parse_pkgbuild_array(ptext, "sha256sums")
        if sums != [digest]:
            errors.append(f"PKGBUILD sha256sums mismatch: expected ['{digest}'], found {sums}")
        if not srcinfo_path.is_file():
            errors.append("Missing distro/arch/.SRCINFO")
        elif srcinfo_path.read_text(encoding="utf-8") != render_srcinfo(ptext):
            errors.append("distro/arch/.SRCINFO is out of sync with PKGBUILD")

    spec_path = root / "distro/rpm/windows-11-kde-theme.spec"
    if not spec_path.is_file():
        errors.append("Missing distro/rpm/windows-11-kde-theme.spec")
    else:
        stext = spec_path.read_text(encoding="utf-8")
        m_name = re.search(r"^Name:\s+(\S+)", stext, flags=re.MULTILINE)
        m_ver = re.search(r"^Version:\s+(\S+)", stext, flags=re.MULTILINE)
        if not m_name or m_name.group(1) != DISTRO_MAP.PACKAGE_NAME:
            errors.append("RPM spec Name != windows-11-kde-theme")
        if not m_ver or m_ver.group(1) != version:
            errors.append(f"RPM spec Version mismatch: expected {version}")

    deb_changelog = root / "debian/changelog"
    deb_control = root / "debian/control"
    if not deb_changelog.is_file() or not deb_control.is_file():
        errors.append("Missing debian/changelog or debian/control")
    else:
        first_line = deb_changelog.read_text(encoding="utf-8").splitlines()[0]
        m_deb = re.match(r"^(\S+)\s+\(([^)-]+)-[^)]+\)", first_line)
        if not m_deb or m_deb.group(1) != DISTRO_MAP.PACKAGE_NAME or m_deb.group(2) != version:
            errors.append(f"debian/changelog top entry mismatch: {first_line}")
        ctext = deb_control.read_text(encoding="utf-8")
        if f"Source: {DISTRO_MAP.PACKAGE_NAME}" not in ctext or f"Package: {DISTRO_MAP.PACKAGE_NAME}" not in ctext:
            errors.append("debian/control Source/Package != windows-11-kde-theme")

    return errors


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", default=str(REPO_ROOT))
    parser.add_argument("--output", default="", help="Output path (default: dist/windows-11-kde-theme-<version>.tar)")
    parser.add_argument("--print-sha256", action="store_true")
    parser.add_argument("--sync-distro", action="store_true")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args(argv)

    root = Path(args.root).resolve()
    version = DISTRO_MAP.resolve_version(root)

    if args.sync_distro:
        digest = sync_distro_files(root)
        print(f"Synchronized distro packaging metadata to v{version} (sha256={digest})")
        return 0

    if args.check:
        errs = check_distro_files(root)
        if errs:
            for e in errs:
                print(f"DISTRO METADATA ERROR: {e}", file=sys.stderr)
            return 1
        print(f"Distro packaging metadata verified (v{version})")
        return 0

    if args.print_sha256:
        print(compute_tarball_sha256(root, version))
        return 0

    out_path = Path(args.output).resolve() if args.output else (root / "dist" / f"{DISTRO_MAP.PACKAGE_NAME}-{version}.tar")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    tmp_path = out_path.with_suffix(".tar.tmp")
    with tmp_path.open("wb") as fp:
        digest = write_deterministic_tarball(root, version, fp)
    os.replace(tmp_path, out_path)
    print(f"Built {out_path} ({out_path.stat().st_size:,} bytes, sha256={digest})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
