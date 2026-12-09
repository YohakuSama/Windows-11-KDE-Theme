#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Single fixed-point RGB8 ICC execution path for Windows wallpaper analysis.

Generate supported matrix/TRC, gray TRC, and forward RGB->XYZ LUT tables
independently. Full-domain verified local tables supply otherwise unmeasured
profile identities to the same executor. No approximate secondary color
engine or v1 runtime receipt.
"""
from bisect import bisect_left
from functools import lru_cache
import hashlib
import math
import os
from pathlib import Path
import stat
import struct

TARGET_SHA = "2B3AA1645779A9E634744FAF9B01E9102B0C9B88FD6DECED7934DF86B949AF7E"
LINK_SIZE = 205204
FULL_MAGIC = b"WMICC002"
FULL_MAX_PROFILES = 6
MAX_LINK_SIZE = 16 * 1024 * 1024
TABLE_WORDS = 768 + 98304 + 3072
TABLE_SIZE = 2 * TABLE_WORDS
FULL_HEADER_SIZE = len(FULL_MAGIC) + 32 + 1
FULL_ENTRY_SIZE = 64 + TABLE_SIZE
FULL_BUNDLE_LIMIT = FULL_HEADER_SIZE + FULL_MAX_PROFILES * FULL_ENTRY_SIZE + 32


def sha(data):
    return hashlib.sha256(data).hexdigest().upper()


def check_location(path):
    if any(p.is_symlink() for p in (path, path.parent, path.parent.parent)):
        raise ValueError("Refusing externally managed ICC replay data")


def full_bundle_path():
    return (Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share"))
            / "windows-modern" / "icc-replay-v2.bin")


def read_private_file(path, limit):
    if not path.exists() and not path.is_symlink():
        return None
    check_location(path)
    try:
        fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    except FileNotFoundError:
        return None
    with os.fdopen(fd, "rb") as stream:
        info = os.fstat(stream.fileno())
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid():
            raise ValueError("ICC replay data is not a user-owned file")
        if info.st_size > limit:
            raise ValueError("ICC replay data exceeds its size bound")
        data = stream.read(limit + 1)
    if len(data) > limit:
        raise ValueError("ICC replay data exceeds its size bound")
    return data


def full_bundle_entries(data):
    """Validate the bounded, canonical local receipt before exposing tables."""
    if (len(data) < FULL_HEADER_SIZE + FULL_ENTRY_SIZE + 32
            or len(data) > FULL_BUNDLE_LIMIT
            or data[:len(FULL_MAGIC)] != FULL_MAGIC
            or data[len(FULL_MAGIC):FULL_HEADER_SIZE-1] != bytes.fromhex(TARGET_SHA)):
        raise ValueError("Unexpected full-domain ICC bundle header")
    count = data[FULL_HEADER_SIZE - 1]
    if (not 1 <= count <= FULL_MAX_PROFILES
            or len(data) != FULL_HEADER_SIZE + count * FULL_ENTRY_SIZE + 32
            or hashlib.sha256(data[:-32]).digest() != data[-32:]):
        raise ValueError("Full-domain ICC bundle failed integrity verification")
    entries = {}
    previous = b""
    for i in range(count):
        offset = FULL_HEADER_SIZE + i * FULL_ENTRY_SIZE
        digest = data[offset:offset+32]
        if digest <= previous:
            raise ValueError("Duplicate or unordered full-domain ICC source")
        previous = digest
        native_digest = data[offset+32:offset+64]
        tables = data[offset+64:offset+FULL_ENTRY_SIZE]
        entries[digest.hex().upper()] = (native_digest, tables)
    return entries


def read_full_bundle(path=None):
    data = read_private_file(full_bundle_path() if path is None else path, FULL_BUNDLE_LIMIT)
    if data is not None:
        full_bundle_entries(data)
    return data


def reference_identity():
    # Only full-domain verified supplemental data participates in runtime
    # cache identity. The retired v1 receipt is never opened.
    full = read_full_bundle()
    return sha(full) if full is not None else None


def read_rgb8_tables(data, *, full_domain=False, source_channels=3):
    """Read the measured RGB8-output mft2 shapes, not a general ICC.

    Three-channel RGB uses a 32-cube; single-channel Gray uses a 128-point
    grid. The gray shape is also generated independently for the reviewed
    v2 D50 single-gamma monitor profile branch.
    """
    if source_channels not in (1, 3):
        raise ValueError("Unexpected ICC source channel count")
    gray = source_channels == 1
    header = b"linkGRAYRGB " if gray else b"linkRGB RGB "
    link_size = 8340 if gray else LINK_SIZE
    grid_size = 128 if gray else 32
    if (not 132 <= len(data) <= MAX_LINK_SIZE or (not full_domain and len(data) != link_size)
            or struct.unpack_from(">I", data)[0] != len(data)
            or data[12:24] != header or data[36:40] != b"acsp"):
        raise ValueError("Invalid RGB8-output device-link header")
    count = struct.unpack_from(">I", data, 128)[0]
    end = 132 + 12 * count
    if end > len(data):
        raise ValueError("Invalid device-link tag count")
    matches = []
    for i in range(count):
        sig, offset, size = struct.unpack_from(">4sII", data, 132 + 12 * i)
        if offset < end or size < 8 or offset + size > len(data):
            raise ValueError("Invalid device-link tag extent")
        if sig == b"A2B0":
            matches.append(data[offset:offset + size])
    if len(matches) != 1:
        raise ValueError("Expected one A2B0 device-link table")
    return read_mft2_tables(matches[0], source_channels, grid_size, 256, 1024)


def read_mft2_tables(tag, source_channels, grid_size, input_count, output_count):
    """Read an explicitly selected, identity-matrix, 16-bit LUT layout."""
    source_words = source_channels * input_count
    grid_words = 3 * grid_size ** source_channels
    output_words = 3 * output_count
    if (len(tag) != 52 + 2 * (source_words + grid_words + output_words)
            or tag[:4] != b"mft2" or tag[8:11] != bytes((source_channels, 3, grid_size))
            or struct.unpack_from(">9i", tag, 12) != (65536, 0, 0, 0, 65536, 0, 0, 0, 65536)
            or struct.unpack_from(">HH", tag, 48) != (input_count, output_count)):
        raise ValueError("Unexpected 16-bit ICC LUT table layout")
    return (struct.unpack_from(f">{source_words}H", tag, 52),
            struct.unpack_from(f">{grid_words}H", tag, 52 + 2 * source_words),
            struct.unpack_from(f">{output_words}H", tag, 52 + 2 * (source_words + grid_words)))


def coordinate(value, grid_size=32):
    if grid_size not in (32, 128):
        raise ValueError("Unreviewed ICC grid extent")
    shift = 5 if grid_size == 32 else 7
    bits = 16 - shift
    code = value * (grid_size - 1) >> shift
    unit = 1 << bits
    return code >> bits, unit if value == 65535 else code & (unit - 1)


class Rgb8Replay:
    """Shared fixed-point RGB8 output for measured RGB and Gray link shapes."""

    def __init__(self, tables):
        source, self.grid, self.target = tables
        if (len(source), len(self.grid), len(self.target)) == (256, 384, 3072):
            grid_size, self.fraction_bits = 128, 9
        elif (len(source), len(self.grid), len(self.target)) == (768, 98304, 3072):
            grid_size, self.fraction_bits = 32, 11
        else:
            raise ValueError("Unexpected RGB8-output table dimensions")
        self.coordinates = tuple(tuple(coordinate(v, grid_size) for v in source[i:i + 256])
                                 for i in range(0, len(source), 256))
        self._t0 = bytes(v >> 8 for v in self.target[:1024])
        self._t1 = bytes(v >> 8 for v in self.target[1024:2048])
        self._t2 = bytes(v >> 8 for v in self.target[2048:3072])
        if self.fraction_bits == 11:
            self._c0 = tuple((p * 3072, f) for p, f in self.coordinates[0])
            self._c1 = tuple((p * 96, f) for p, f in self.coordinates[1])
            self._c2 = tuple((p * 3, f) for p, f in self.coordinates[2])
        else:
            self._c0 = tuple((p * 3, f) for p, f in self.coordinates[0])

    def convert(self, red, green=None, blue=None):
        grid = self.grid
        t0, t1, t2 = self._t0, self._t1, self._t2
        if self.fraction_bits == 9:
            if green is not None or blue is not None:
                raise TypeError("Gray ICC input requires one channel")
            p0, frac = self._c0[red]
            p1 = p0 + 3
            w0 = 512 - frac
            i0 = (grid[p0] * w0 + grid[p1] * frac) >> 15
            i1 = (grid[p0 + 1] * w0 + grid[p1 + 1] * frac) >> 15
            i2 = (grid[p0 + 2] * w0 + grid[p1 + 2] * frac) >> 15
            return (
                t0[0 if i0 < 0 else (1023 if i0 > 1023 else i0)],
                t1[0 if i1 < 0 else (1023 if i1 > 1023 else i1)],
                t2[0 if i2 < 0 else (1023 if i2 > 1023 else i2)],
            )
        if green is None or blue is None:
            raise TypeError("RGB ICC input requires three channels")
        pr, fr = self._c0[red]
        pg, fg = self._c1[green]
        pb, fb = self._c2[blue]
        p0 = pr + pg + pb
        # Inline 3-way sort (zero list/tuple allocation vs sorted()).
        if fr >= fg:
            if fg >= fb:
                f1, s1, f2, s2, f3, s3 = fr, 3072, fg, 96, fb, 3
            elif fr >= fb:
                f1, s1, f2, s2, f3, s3 = fr, 3072, fb, 3, fg, 96
            else:
                f1, s1, f2, s2, f3, s3 = fb, 3, fr, 3072, fg, 96
        else:
            if fr >= fb:
                f1, s1, f2, s2, f3, s3 = fg, 96, fr, 3072, fb, 3
            elif fg >= fb:
                f1, s1, f2, s2, f3, s3 = fg, 96, fb, 3, fr, 3072
            else:
                f1, s1, f2, s2, f3, s3 = fb, 3, fg, 96, fr, 3072
        p1 = p0 + s1
        p2 = p1 + s2
        p3 = p2 + s3
        w0 = 2048 - f1; w1 = f1 - f2; w2 = f2 - f3; w3 = f3
        i0 = (grid[p0] * w0 + grid[p1] * w1 + grid[p2] * w2 + grid[p3] * w3) >> 17
        i1 = (grid[p0 + 1] * w0 + grid[p1 + 1] * w1 + grid[p2 + 1] * w2 + grid[p3 + 1] * w3) >> 17
        i2 = (grid[p0 + 2] * w0 + grid[p1 + 2] * w1 + grid[p2 + 2] * w2 + grid[p3 + 2] * w3) >> 17
        return (
            t0[0 if i0 < 0 else (1023 if i0 > 1023 else i0)],
            t1[0 if i1 < 0 else (1023 if i1 > 1023 else i1)],
            t2[0 if i2 < 0 else (1023 if i2 > 1023 else i2)],
        )


def mft2_output_curve(samples):
    """Resample a 16-bit mft2 output table to the native 1024-entry curve."""
    count = len(samples)
    if not 2 <= count <= 4096:
        raise ValueError("ICC LUT output curve exceeds native bounds")
    step = ((count - 1) << 20) // 1023
    result = []
    for code in range(1024):
        position = (step * code + 16) >> 5
        i, f = position >> 15, position & 32767
        value = samples[i]
        if f:
            value += ((samples[i + 1] - value) * f + 16383) >> 15
        result.append(value)
    return tuple(result)


# Standard sRGB target: the three XYZ colorants in signed 16.16 units.
# These are colorimetric parameters, not a native profile or captured LUT.
SRGB_COLORANTS = ((28578, 25241, 9376), (14581, 46981, 3972), (912, 6362, 46799))
D50 = (63190, 65536, 54061)
# Legacy registered sRGB v2 profile records D65 media white but its
# colorants are already D50-adapted. Relative intent uses those colorants.
D65_MEDIA_WHITE = (62289, 65536, 71372)
GENERATED_GRID_SHA = "61A243BB0A50A4B0346873DA3D9C6F20FDDC7EC2945DD8946B6DD2E8D93658B2"
GENERATED_OUTPUT_SHA = "1943A4178D0F62F28694CE524D529A944F04CBB4E7E9FC4722ABC906A13BF216"
GENERATED_SOURCE_SHA = {
    "47FDA5236B74B9F11DA23C9834FAE1DBF0C0E195DEBEB22EFD147268C1CEC98C": "888A2852424F361D9A87E68B17365304A7B49CFE4FCA63D22A0EFF13620F0ED3",
    "BC77188D9AABAF2F17730FBE0C3B3954579190954C6E273C35C33D52CFB193B6": "8B814990ADF93775BF8BFAF2C3A54DCEDE47D1F68E81809388E7E1D9624B24D6",
    "3633820C700F656C83A23C1D0DAA20214E73D040AB13E6B87262CEF513D0B5CA": "CDEAE3D012117A4CA09205FD85AC6674096EB179E1CC8FAE0A4287566A0F0E0F",
    "6A907D854C58B4625AADACA152438EE1BC857B46EE106D31381208493023B268": "A59D9DE387CF63271412822721FED6A6338EAD3F6EA0CB3A84E47E3DDA7EACE5",
}


GRAY_GRID_SHA = "6C980519309C8832E202F47DF12C643FCCD383420D9541A5441CB5F6C80FFD07"
GRAY_SOURCE_SHA = {
    "FCA615D30B83A208A33AFB4A4FF7EAE18AD3F9BB66EE2872619ACA101A044AC4": "D662C4C21DD794858E0DFA48F16CC34CAD14FDECA787158616CA13F2FE75C28C",
    "CC2F4242F64AA4624D41A3853547F84BBF861A221C738D742959019169085B28": "AF1ADA4828EE82513F952133C77C7931EC306EBEC15183738E5D2B60F2A9CB47",
}
RGB_LUT_GRID_SHA = {
    "D32E4F221D8FBA508546D930EC200C200AEAAAE95EA22E23331B68D3495BF1A4": "357FDE14468585C277429B10365386A8F7E12A90FCAFFAB53CB9E169A644E052",
    "086832DEE2195FBFC5FAF48A48C30CF2301D70CBA9C92CA46C11E6257C5DBB18": "9A868B64B7B4D70880C338662E01CE448F66207B58AE7E09DA1F17F3644477FC",
}


class UnsupportedMatrixProfile(ValueError):
    """Outside the reviewed matrix/TRC generation branches."""


def icc_tag_directory(data):
    """Validate a bounded ICC profile directory before accessing its tags."""
    if (not isinstance(data, bytes) or not 132 <= len(data) <= 1024 * 1024
            or struct.unpack_from(">I", data)[0] != len(data)
            or data[36:40] != b"acsp"):
        raise UnsupportedMatrixProfile("Invalid ICC profile header")
    count = struct.unpack_from(">I", data, 128)[0]
    end = 132 + 12 * count
    if count > 128 or end > len(data):
        raise UnsupportedMatrixProfile("Invalid ICC profile tag directory")
    tags = {}
    extents = []
    for sig, offset, size in struct.iter_unpack(">4sII", data[132:end]):
        if (sig in tags or offset % 4 or offset < end or size < 8
                or offset + size > len(data)):
            raise UnsupportedMatrixProfile("Invalid ICC profile tag extent")
        extent = (offset, offset + size)
        if any(extent != previous and extent[0] < previous[1] and previous[0] < extent[1]
               for previous in extents):
            raise UnsupportedMatrixProfile("Overlapping ICC profile tags")
        extents.append(extent)
        tags[sig] = data[offset:offset + size]
    return tags


def matrix_profile_tags(data, *, gray=False):
    allowed_classes = (b"mntr", b"scnr", b"prtr") if gray else (b"mntr", b"scnr")
    if (not isinstance(data, bytes) or not 132 <= len(data) <= 1024 * 1024
            or struct.unpack_from(">I", data)[0] != len(data)
            or data[8] not in (2, 4) or data[12:16] not in allowed_classes
            or data[16:24] != (b"GRAYXYZ " if gray else b"RGB XYZ ")
            or data[36:40] != b"acsp" or struct.unpack_from(">3i", data, 68) != D50):
        raise UnsupportedMatrixProfile("Expected a reviewed D50 matrix or gray profile")
    tags = icc_tag_directory(data)
    # The native forward transform checks A2B1 and A2B0 before the matrix.
    # B2A tables describe the opposite direction and do not displace it.
    # Keep every forward LUT outside this generator.
    allowed = {b"rXYZ", b"gXYZ", b"bXYZ", b"rTRC", b"gTRC", b"bTRC", b"wtpt",
               b"desc", b"cprt", b"chad", b"chrm", b"dmnd", b"dmdd", b"tech",
               b"view", b"vued", b"lumi", b"meas", b"meta", b"bkpt",
               b"B2A0", b"B2A1", b"B2A2"}
    if gray:
        allowed = {b"kTRC", b"wtpt", b"desc", b"cprt", b"bkpt", b"chad"}
    if set(tags) - allowed:
        raise UnsupportedMatrixProfile("ICC profile has unreviewed transform or metadata tags")
    white = tags.get(b"wtpt", b"")
    if (len(white) != 20 or white[:4] != b"XYZ "
            or struct.unpack_from(">3i", white, 8) not in ((D50,) if gray else (D50, D65_MEDIA_WHITE))):
        raise UnsupportedMatrixProfile("Media white outside the reviewed relative-intent branch")
    black = tags.get(b"bkpt")
    if black is not None and (len(black) != 20 or black[:4] != b"XYZ "
                              or struct.unpack_from(">3i", black, 8) != (0, 0, 0)):
        raise UnsupportedMatrixProfile("Unreviewed media black point")
    return tags


def matrix_colorants(tags):
    columns = []
    for key in (b"rXYZ", b"gXYZ", b"bXYZ"):
        value = tags.get(key, b"")
        if len(value) != 20 or value[:4] != b"XYZ ":
            raise UnsupportedMatrixProfile("Missing RGB colorant")
        columns.append(struct.unpack_from(">3i", value, 8))
    matrix = tuple(zip(*columns))
    if (any(not 0 <= v <= 131072 for row in matrix for v in row)
            or any(abs(sum(row) - white) > 16 for row, white in zip(matrix, D50))):
        raise UnsupportedMatrixProfile("RGB colorants outside the reviewed D50 matrix range")
    return matrix


def _round_signed_ratio(numerator, denominator):
    if denominator <= 0:
        raise UnsupportedMatrixProfile("Invalid matrix determinant")
    magnitude = (2 * abs(numerator) + denominator) // (2 * denominator)
    return -magnitude if numerator < 0 else magnitude


def _inverse_parts(matrix):
    a, b, c = zip(*matrix)

    def cross(x, y):
        return (x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2],
                x[0] * y[1] - x[1] * y[0])

    adj = (cross(b, c), cross(c, a), cross(a, b))
    det = sum(x * y for x, y in zip(a, adj[0]))
    if det <= 0:
        raise UnsupportedMatrixProfile("Expected a positive matrix determinant")
    return adj, det


def _checked_matrix(matrix):
    if (len(matrix) != 3 or any(len(row) != 3 for row in matrix)
            or any(type(v) is not int or abs(v) > 131072 for row in matrix for v in row)):
        raise UnsupportedMatrixProfile("ICC matrix outside signed 16.16 bounds")


def _checked_stage(matrix):
    for row in matrix:
        low = sum(min(v, 0) for v in row) * 16384 + 511
        high = sum(max(v, 0) for v in row) * 16384 + 511
        if low < -(1 << 31) or high >= 1 << 31:
            raise UnsupportedMatrixProfile("Matrix accumulator outside signed 32-bit range")
    return matrix


def _destination_stage(target):
    _checked_matrix(target)
    adj, det = _inverse_parts(target)
    if any(abs(v) * 2 * 65536 > 16 * det for row in adj for v in row):
        raise UnsupportedMatrixProfile("Destination inverse outside reviewed bounds")
    return _checked_stage(tuple(tuple(_round_signed_ratio(v * 2 * 65536 * 16368, det)
                                      for v in row) for row in adj))


@lru_cache(maxsize=1)
def _identity_curve():
    return tuple(min(65535, (2047 + i * 262396) >> 12) for i in range(1024))


def _matrix_stage(rgb, matrix, identity):
    r, g, b = (((v - (v >> 8)) * 257 >> 8) + 2 >> 2 for v in rgb)
    result = []
    for a, c, d in matrix:
        coordinate = min(261888, max(0, (r * a + g * c + b * d + 511) >> 10))
        index, fraction = coordinate >> 8, coordinate & 255
        result.append((identity[index] * (256 - fraction)
                       + identity[min(index + 1, 1023)] * fraction) >> 8)
    return result


@lru_cache(maxsize=4)
def build_matrix_grid(source, target):
    """Generate the staged 32-cube from signed ICC 16.16 colorants (inlined fast path)."""
    _checked_matrix(source)
    _inverse_parts(source)
    first = _checked_stage(tuple(tuple(_round_signed_ratio(v * 16368, 2 * 65536)
                                       for v in row) for row in source))
    second = _destination_stage(target)
    axis_q = tuple((((v - (v >> 8)) * 257 >> 8) + 2) >> 2
                   for v in ((i << 11) | (i << 6) | (i << 1) | (i >> 4) for i in range(32)))
    ident = _identity_curve()
    ident_pad = ident + (ident[-1],)
    (a0, c0, d0), (a1, c1, d1), (a2, c2, d2) = first
    (sa0, sc0, sd0), (sa1, sc1, sd1), (sa2, sc2, sd2) = second
    r_terms = [(r * a0 + 511, r * a1 + 511, r * a2 + 511) for r in axis_q]
    g_terms = [(g * c0, g * c1, g * c2) for g in axis_q]
    b_terms = [(b * d0, b * d1, b * d2) for b in axis_q]
    cube = [0] * 98304
    out_i = 0
    for r0, r1, r2 in r_terms:
        for g0, g1, g2 in g_terms:
            rg0 = r0 + g0; rg1 = r1 + g1; rg2 = r2 + g2
            for b0, b1, b2 in b_terms:
                x0 = (rg0 + b0) >> 10
                x0 = 0 if x0 < 0 else (261888 if x0 > 261888 else x0)
                idx = x0 >> 8; fr = x0 & 255
                m0 = (ident[idx] * (256 - fr) + ident_pad[idx + 1] * fr) >> 8
                m0 = (((m0 - (m0 >> 8)) * 257 >> 8) + 2) >> 2

                x1 = (rg1 + b1) >> 10
                x1 = 0 if x1 < 0 else (261888 if x1 > 261888 else x1)
                idx = x1 >> 8; fr = x1 & 255
                m1 = (ident[idx] * (256 - fr) + ident_pad[idx + 1] * fr) >> 8
                m1 = (((m1 - (m1 >> 8)) * 257 >> 8) + 2) >> 2

                x2 = (rg2 + b2) >> 10
                x2 = 0 if x2 < 0 else (261888 if x2 > 261888 else x2)
                idx = x2 >> 8; fr = x2 & 255
                m2 = (ident[idx] * (256 - fr) + ident_pad[idx + 1] * fr) >> 8
                m2 = (((m2 - (m2 >> 8)) * 257 >> 8) + 2) >> 2

                y0 = (m0 * sa0 + m1 * sc0 + m2 * sd0 + 511) >> 10
                y0 = 0 if y0 < 0 else (261888 if y0 > 261888 else y0)
                idx = y0 >> 8; fr = y0 & 255
                cube[out_i] = (ident[idx] * (256 - fr) + ident_pad[idx + 1] * fr) >> 8

                y1 = (m0 * sa1 + m1 * sc1 + m2 * sd1 + 511) >> 10
                y1 = 0 if y1 < 0 else (261888 if y1 > 261888 else y1)
                idx = y1 >> 8; fr = y1 & 255
                cube[out_i + 1] = (ident[idx] * (256 - fr) + ident_pad[idx + 1] * fr) >> 8

                y2 = (m0 * sa2 + m1 * sc2 + m2 * sd2 + 511) >> 10
                y2 = 0 if y2 < 0 else (261888 if y2 > 261888 else y2)
                idx = y2 >> 8; fr = y2 & 255
                cube[out_i + 2] = (ident[idx] * (256 - fr) + ident_pad[idx + 1] * fr) >> 8
                out_i += 3
    return tuple(cube)


@lru_cache(maxsize=1)
def build_gray_grid():
    """Reconstruct the reviewed v2 D50 Gray-to-XYZ stage and sRGB inverse."""
    identity = _identity_curve()
    second = _destination_stage(SRGB_COLORANTS)
    # Native gray stage uses zero and a fixed relative-intent XYZ endpoint.
    endpoint = (31594, 32767, 27105)
    grid = []
    for n in range(128):
        word = (n << 9) | (n << 2) | (n >> 5)
        q = 65536 if n == 127 else ((word - (word >> 15)) >> 1) << 1
        xyz = []
        for value in endpoint:
            raw = q * value
            x = raw + (raw >> 16)
            position = (x - (x >> 10)) >> 6
            index, fraction = position >> 16, position & 65535
            xyz.append((identity[index] * (65536 - fraction)
                        + identity[min(index + 1, 1023)] * fraction) >> 16)
        grid.extend(_matrix_stage(xyz, second, identity))
    result = tuple(grid)
    if _table_hash(result) != GRAY_GRID_SHA:
        raise ValueError("Generated gray ICC grid differs from the native reference")
    return result

def sampled_input_curve(samples):
    """Common 16-bit sampled input curve for matrix and mft2 RGB8 paths."""
    count = len(samples)
    if not 2 <= count < 8192:
        raise UnsupportedMatrixProfile("Sampled ICC curve exceeds native bounds")
    if any(a > b for a, b in zip(samples, samples[1:])):
        raise UnsupportedMatrixProfile("Nonmonotone sampled tone curve")
    # Native sampled-curve construction uses a Q18 step and Q15
    # position. A rounded position may hit the final sample exactly.
    step = ((count - 1) << 18) // 255
    result = []
    for code in range(256):
        position = (step * code + 4) >> 3
        i, f = position >> 15, position & 32767
        value = samples[i]
        if f:
            delta = (samples[i + 1] - value) >> 1
            value += ((delta * f >> 1) + 4095) >> 13
        result.append(value)
    return tuple(result)


def matrix_input_curve(tag):
    """Generate the native 256-entry input curve for supported ICC TRCs."""
    if len(tag) < 12:
        raise UnsupportedMatrixProfile("Truncated ICC input tone curve")
    if tag[:4] == b"curv":
        count = struct.unpack_from(">I", tag, 8)[0]
        if count >= 8192 or len(tag) != 12 + 2 * count:
            raise UnsupportedMatrixProfile("Sampled ICC curve exceeds native bounds")
        if count == 0:
            return tuple(i * 257 for i in range(256))
        samples = struct.unpack_from(f">{count}H", tag, 12)
        if count > 1:
            return sampled_input_curve(samples)
        gamma = samples[0] / 256
        evaluate = lambda x: x if gamma == 1 else x ** gamma
    elif tag[:4] == b"para":
        kind = struct.unpack_from(">H", tag, 8)[0]
        sizes = (1, 3, 4, 5, 7)
        if kind >= len(sizes) or len(tag) != 12 + 4 * sizes[kind]:
            raise UnsupportedMatrixProfile("Invalid parametric tone curve")
        params = tuple(v / 65536 for v in struct.unpack_from(f">{sizes[kind]}i", tag, 12))
        gamma = params[0]
        if kind == 0:
            evaluate = lambda x: x if gamma == 1 else x ** gamma
        else:
            a, b = params[1:3]
            if a <= 0:
                raise UnsupportedMatrixProfile("Invalid parametric tone curve scale")
            if kind in (1, 2):
                threshold = -b / a
                offset = params[3] if kind == 2 else 0
                evaluate = lambda x: (a * x + b) ** gamma + offset if x >= threshold else offset
            else:
                c, d = params[3:5]
                e, f = params[5:7] if kind == 4 else (0, 0)
                if c < 0 or not 0 <= d <= 1 or a * d + b < 0:
                    raise UnsupportedMatrixProfile("Invalid parametric tone curve branch")
                evaluate = lambda x: (a * x + b) ** gamma + e if x >= d else c * x + f
    else:
        raise UnsupportedMatrixProfile("Unreviewed tone curve type")
    if not 0 < gamma <= 16:
        raise UnsupportedMatrixProfile("Tone curve gamma outside reviewed bounds")

    def sample(code):
        try:
            value = evaluate(code * (1.0 / 255.0))
        except (ArithmeticError, ValueError) as error:
            raise UnsupportedMatrixProfile("Invalid analytic tone curve") from error
        if not isinstance(value, (float, int)) or not math.isfinite(value):
            raise UnsupportedMatrixProfile("Invalid analytic tone curve")
        # Native analytic callbacks clamp to the normalized interval.
        return math.floor(min(1, max(0, value)) * 65535)

    anchors = [sample(code) for code in (*range(0, 256, 4), 255)]
    if any(a > b for a, b in zip(anchors, anchors[1:])):
        raise UnsupportedMatrixProfile("Nonmonotone analytic tone curve")
    result = [anchors[i // 4] + ((anchors[i // 4 + 1] - anchors[i // 4])
                                 * (i % 4) * 2 + 4) // 8 for i in range(252)]
    result.extend(anchors[63] + ((anchors[64] - anchors[63]) * (i - 252) * 2 + 3) // 6
                  for i in range(252, 256))
    # For exponents below one, the original generator evaluates the first
    # four input codes directly instead of interpolating from zero.
    if gamma < 1:
        result[:4] = [sample(i) for i in range(4)]
    if any(a > b for a, b in zip(result, result[1:])):
        raise UnsupportedMatrixProfile("Nonmonotone generated tone curve")
    return tuple(result)


def _table_hash(table):
    return sha(struct.pack(f">{len(table)}H", *table))


@lru_cache(maxsize=1)
def srgb_output_curve():
    # The measured registered-sRGB TRC equals these 1024 mathematically
    # sampled standard sRGB values, including every rounded 16-bit entry.
    def srgb_decode(x):
        return x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4

    curve = tuple(math.floor(65535 * srgb_decode(i / 1023) + 0.5) for i in range(1024))
    values = []
    for i in range(1024):
        x = (i * 65535 + 511) // 1023
        k = min(1022, max(0, bisect_left(curve, x) - 1))
        value = k * 65536 // 1023 + (x - curve[k]) * 65536 // ((curve[k + 1] - curve[k]) * 1023)
        values.append(min(65535, max(0, value)))
    result = tuple(values) * 3
    if _table_hash(result) != GENERATED_OUTPUT_SHA:
        raise ValueError("Generated standard sRGB output curve differs from the native reference")
    return result


def generate_matrix_tables(profile):
    tags = matrix_profile_tags(profile)
    source = tuple(v for key in (b"rTRC", b"gTRC", b"bTRC")
                   for v in matrix_input_curve(tags.get(key, b"")))
    grid = build_matrix_grid(matrix_colorants(tags), SRGB_COLORANTS)
    target = srgb_output_curve()
    # These four full-domain measurements are hard acceptance anchors, not
    # stored conversion tables. Other supported profiles are generated
    # by the same reviewed branch, but have not been individually measured.
    expected = GENERATED_SOURCE_SHA.get(sha(profile))
    if expected is not None and (_table_hash(source) != expected or _table_hash(grid) != GENERATED_GRID_SHA):
        raise ValueError("Generated ICC tables differ from the native reference")
    return source, grid, target


def generate_gray_tables(profile):
    tags = matrix_profile_tags(profile, gray=True)
    curve = tags.get(b"kTRC", b"")
    # The native gray monitor setup calls the same 256-entry forward
    # curve dispatcher as the RGB matrix setup. Parametric curves need
    # ICC v4; sampled and gamma curves share the curv path.
    if curve[:4] == b"para" and profile[8] != 4:
        raise UnsupportedMatrixProfile("Parametric gray tone curve requires ICC v4")
    source = matrix_input_curve(curve)
    expected = GRAY_SOURCE_SHA.get(sha(profile))
    if expected is not None and _table_hash(source) != expected:
        raise ValueError("Generated gray ICC input curve differs from the native reference")
    return source, build_gray_grid(), srgb_output_curve()


def mft1_output_curve(samples):
    """Expand a 256-byte mft1 output table to the native 1024-entry curve."""
    if len(samples) != 256:
        raise UnsupportedMatrixProfile("Expected 256-byte mft1 output curve")
    # icm32 0x180018f84 interpolates 0..1020 at Q12 quarter-steps with +0x800
    # rounding, repeats entry 1020 through 1023, and scales bytes by 257.
    result = []
    for code in range(1021):
        i, f = code >> 2, (code & 3) << 10
        value = samples[i]
        if f:
            value += ((samples[i + 1] - value) * f + 2048) >> 12
        result.append((value & 255) * 257)
    result.extend((result[-1],) * 3)
    return tuple(result)


def _build_rgb_clut_grid(grid_dims, clut, out_curves_1024, *, precision=2):
    """Normalize a 3->3 RGB->XYZ CLUT stage into the shared 32-cube."""
    g0, g1, g2 = grid_dims
    if (any(not 2 <= g <= 40 for g in grid_dims) or g0 * g1 * g2 > 65536
            or precision not in (1, 2)):
        raise UnsupportedMatrixProfile("ICC CLUT dimensions outside reviewed bounds")
    # Forward RGB stages detach their 256-entry input curves into tables[0]
    # and evaluate the 32-cube against pre-scaled identity input curves
    # (icm32 0x18001d549 / 0x180022044 / 0x180012f5c).
    scaled_in = [
        tuple((((i * 257 * 65536) // 65535) * (g - 1) // g) & 0xFFFF
              for i in range(256)) + (0,)
        for g in grid_dims
    ]
    is_pow2 = g0 == g1 == g2 and (g0 & (g0 - 1)) == 0
    k = (g0 - 1).bit_length() if is_pow2 else 0
    axis = tuple((i << 11) | (i << 6) | (i << 1) | (i >> 4) for i in range(32))
    # Precompute the 32 input positions per channel once (instead of 32,768 times).
    p_axis = []
    for ch in range(3):
        sc = scaled_in[ch]
        vals = []
        for v16 in axis:
            d = v16 - (v16 >> 8)
            idx, frac = d >> 8, d & 0xFF
            vals.append(((sc[idx] * (256 - frac) + sc[idx + 1] * frac) >> 8) & 0xFFFF)
        p_axis.append(tuple(vals))
    second = _destination_stage(SRGB_COLORANTS)
    (sa0, sc0, sd0), (sa1, sc1, sd1), (sa2, sc2, sd2) = second
    ident = _identity_curve()
    ident_pad = ident + (ident[-1],)
    ot0, ot1, ot2 = (c + (c[-1],) for c in out_curves_1024)
    cube = [0] * 98304
    out_i = 0
    if is_pow2:
        shift = 16 - k
        w_scale = 1 << shift
        f_mask = w_scale - 1
        idx_mask = (g0 - 1) << shift
        shr_extra = shift - 10
        s_r = 1 << (2 * k); s_g = 1 << k; s_b = 1
        r_info = [(((pv & idx_mask) >> shift) << (2 * k), pv & f_mask, s_r if pv < idx_mask else 0) for pv in p_axis[0]]
        g_info = [(((pv & idx_mask) >> shift) << k, pv & f_mask, s_g if pv < idx_mask else 0) for pv in p_axis[1]]
        b_info = [((pv & idx_mask) >> shift, pv & f_mask, s_b if pv < idx_mask else 0) for pv in p_axis[2]]
    else:
        w_scale = 65536
        shr_extra = 6
        str0, str1, str2 = g1 * g2 * 3, g2 * 3, 3
        r_info = [(q >> 16, q & 0xFFFF, str0 if (q >> 16) < g0 - 1 else 0) for q in (pv * g0 for pv in p_axis[0])]
        g_info = [(q >> 16, q & 0xFFFF, str1 if (q >> 16) < g1 - 1 else 0) for q in (pv * g1 for pv in p_axis[1])]
        b_info = [(q >> 16, q & 0xFFFF, str2 if (q >> 16) < g2 - 1 else 0) for q in (pv * g2 for pv in p_axis[2])]

    for rb, fr, sr in r_info:
        for gb, fg, sg in g_info:
            base_rg = (rb | gb) if is_pow2 else ((rb * g1 + gb) * g2)
            for bb, fb, sb in b_info:
                if is_pow2:
                    base = (base_rg | bb) * 3
                    if fr >= fg:
                        if fg >= fb:
                            f_hi, f_mid, f_lo, s0, s1, s2 = fr, fg, fb, sr, sr | sg, sr | sg | sb
                        elif fr >= fb:
                            f_hi, f_mid, f_lo, s0, s1, s2 = fr, fb, fg, sr, sr | sb, sr | sb | sg
                        else:
                            f_hi, f_mid, f_lo, s0, s1, s2 = fb, fr, fg, sb, sb | sr, sb | sr | sg
                    else:
                        if fr >= fb:
                            f_hi, f_mid, f_lo, s0, s1, s2 = fg, fr, fb, sg, sg | sr, sg | sr | sb
                        elif fg >= fb:
                            f_hi, f_mid, f_lo, s0, s1, s2 = fg, fb, fr, sg, sg | sb, sg | sb | sr
                        else:
                            f_hi, f_mid, f_lo, s0, s1, s2 = fb, fg, fr, sb, sb | sg, sb | sg | sr
                    n0 = base; n1 = base + s0 * 3; n2 = base + s1 * 3; n3 = base + s2 * 3
                else:
                    base = (base_rg + bb) * 3
                    if fr >= fg:
                        if fg >= fb:
                            f_hi, f_mid, f_lo, o0, o1, o2 = fr, fg, fb, sr, sr + sg, sr + sg + sb
                        elif fr >= fb:
                            f_hi, f_mid, f_lo, o0, o1, o2 = fr, fb, fg, sr, sr + sb, sr + sb + sg
                        else:
                            f_hi, f_mid, f_lo, o0, o1, o2 = fb, fr, fg, sb, sb + sr, sb + sr + sg
                    else:
                        if fr >= fb:
                            f_hi, f_mid, f_lo, o0, o1, o2 = fg, fr, fb, sg, sg + sr, sg + sr + sb
                        elif fg >= fb:
                            f_hi, f_mid, f_lo, o0, o1, o2 = fg, fb, fr, sg, sg + sb, sg + sb + sr
                        else:
                            f_hi, f_mid, f_lo, o0, o1, o2 = fb, fg, fr, sb, sb + sg, sb + sg + sr
                    n0 = base; n1 = base + o0; n2 = base + o1; n3 = base + o2
                w0 = w_scale - f_hi; w1 = f_hi - f_mid; w2 = f_mid - f_lo; w3 = f_lo
                if precision == 2:
                    acc0 = (clut[n0] * w0 + clut[n1] * w1 + clut[n2] * w2 + clut[n3] * w3) & 0xFFFFFFFF
                    x0 = (acc0 + (acc0 >> 16)) & 0xFFFFFFFF; pos0 = ((x0 - (x0 >> 10)) & 0xFFFFFFFF) >> shr_extra
                    acc1 = (clut[n0 + 1] * w0 + clut[n1 + 1] * w1 + clut[n2 + 1] * w2 + clut[n3 + 1] * w3) & 0xFFFFFFFF
                    x1 = (acc1 + (acc1 >> 16)) & 0xFFFFFFFF; pos1 = ((x1 - (x1 >> 10)) & 0xFFFFFFFF) >> shr_extra
                    acc2 = (clut[n0 + 2] * w0 + clut[n1 + 2] * w1 + clut[n2 + 2] * w2 + clut[n3 + 2] * w3) & 0xFFFFFFFF
                    x2 = (acc2 + (acc2 >> 16)) & 0xFFFFFFFF; pos2 = ((x2 - (x2 >> 10)) & 0xFFFFFFFF) >> shr_extra
                else:
                    sh = 8 - shr_extra
                    acc0 = (clut[n0] * w0 + clut[n1] * w1 + clut[n2] * w2 + clut[n3] * w3) & 0xFFFFFFFF
                    x0 = (acc0 + (acc0 >> 8) + (acc0 >> 16)) & 0xFFFFFFFF; x0 = (x0 - (x0 >> 10)) & 0xFFFFFFFF
                    pos0 = (x0 << sh) if sh >= 0 else (x0 >> -sh)
                    acc1 = (clut[n0 + 1] * w0 + clut[n1 + 1] * w1 + clut[n2 + 1] * w2 + clut[n3 + 1] * w3) & 0xFFFFFFFF
                    x1 = (acc1 + (acc1 >> 8) + (acc1 >> 16)) & 0xFFFFFFFF; x1 = (x1 - (x1 >> 10)) & 0xFFFFFFFF
                    pos1 = (x1 << sh) if sh >= 0 else (x1 >> -sh)
                    acc2 = (clut[n0 + 2] * w0 + clut[n1 + 2] * w1 + clut[n2 + 2] * w2 + clut[n3 + 2] * w3) & 0xFFFFFFFF
                    x2 = (acc2 + (acc2 >> 8) + (acc2 >> 16)) & 0xFFFFFFFF; x2 = (x2 - (x2 >> 10)) & 0xFFFFFFFF
                    pos2 = (x2 << sh) if sh >= 0 else (x2 >> -sh)
                oi = pos0 >> 16; of = pos0 & 0xFFFF
                m0 = ((ot0[oi] * (65536 - of) + ot0[oi + 1] * of) >> 16) & 0xFFFF
                m0 = (((m0 - (m0 >> 8)) * 257 >> 8) + 2) >> 2
                oi = pos1 >> 16; of = pos1 & 0xFFFF
                m1 = ((ot1[oi] * (65536 - of) + ot1[oi + 1] * of) >> 16) & 0xFFFF
                m1 = (((m1 - (m1 >> 8)) * 257 >> 8) + 2) >> 2
                oi = pos2 >> 16; of = pos2 & 0xFFFF
                m2 = ((ot2[oi] * (65536 - of) + ot2[oi + 1] * of) >> 16) & 0xFFFF
                m2 = (((m2 - (m2 >> 8)) * 257 >> 8) + 2) >> 2

                y0 = (m0 * sa0 + m1 * sc0 + m2 * sd0 + 511) >> 10
                y0 = 0 if y0 < 0 else (261888 if y0 > 261888 else y0)
                idx = y0 >> 8; fr2 = y0 & 255
                cube[out_i] = (ident[idx] * (256 - fr2) + ident_pad[idx + 1] * fr2) >> 8

                y1 = (m0 * sa1 + m1 * sc1 + m2 * sd1 + 511) >> 10
                y1 = 0 if y1 < 0 else (261888 if y1 > 261888 else y1)
                idx = y1 >> 8; fr2 = y1 & 255
                cube[out_i + 1] = (ident[idx] * (256 - fr2) + ident_pad[idx + 1] * fr2) >> 8

                y2 = (m0 * sa2 + m1 * sc2 + m2 * sd2 + 511) >> 10
                y2 = 0 if y2 < 0 else (261888 if y2 > 261888 else y2)
                idx = y2 >> 8; fr2 = y2 & 255
                cube[out_i + 2] = (ident[idx] * (256 - fr2) + ident_pad[idx + 1] * fr2) >> 8
                out_i += 3
    return tuple(cube)


def _parse_mab_curves(tag, offset, channels, *, output=False):
    if offset < 32 or offset % 4 or offset >= len(tag):
        raise UnsupportedMatrixProfile("Invalid ICC lutAToB curve offset")
    pos = offset
    curves = []
    sizes = (1, 3, 4, 5, 7)
    for _ in range(channels):
        if pos + 12 > len(tag):
            raise UnsupportedMatrixProfile("Truncated ICC lutAToB curve")
        sig = tag[pos:pos + 4]
        if sig == b"curv":
            count = struct.unpack_from(">I", tag, pos + 8)[0]
            end = pos + 12 + 2 * count
            if end > len(tag) or count >= (4097 if output else 8192):
                raise UnsupportedMatrixProfile("ICC lutAToB sampled curve exceeds bounds")
            if not output:
                curves.append(matrix_input_curve(tag[pos:end]))
            elif count == 0:
                curves.append(mft2_output_curve((0, 65535)))
            elif count == 1:
                if struct.unpack_from(">H", tag, pos + 12)[0] != 256:
                    raise UnsupportedMatrixProfile("Analytic lutAToB B-curve gamma is unreviewed")
                curves.append(mft2_output_curve((0, 65535)))
            else:
                curves.append(mft2_output_curve(struct.unpack_from(f">{count}H", tag, pos + 12)))
        elif sig == b"para":
            kind = struct.unpack_from(">H", tag, pos + 8)[0]
            if kind >= len(sizes):
                raise UnsupportedMatrixProfile("Invalid ICC lutAToB parametric curve")
            end = pos + 12 + 4 * sizes[kind]
            if end > len(tag):
                raise UnsupportedMatrixProfile("Truncated ICC lutAToB parametric curve")
            if not output:
                curves.append(matrix_input_curve(tag[pos:end]))
            elif kind == 0 and struct.unpack_from(">i", tag, pos + 12)[0] == 65536:
                curves.append(mft2_output_curve((0, 65535)))
            else:
                raise UnsupportedMatrixProfile("Analytic lutAToB B-curve is unreviewed")
        else:
            raise UnsupportedMatrixProfile("Unreviewed ICC lutAToB curve type")
        pos = (end + 3) & ~3
    return tuple(curves)


def rgb_lut_profile_tag(data):
    """Validate an RGB->XYZ forward LUT profile and select its relative-intent tag."""
    if (not isinstance(data, bytes) or not 132 <= len(data) <= 1024 * 1024
            or struct.unpack_from(">I", data)[0] != len(data)
            or data[8] not in (2, 4)
            or data[12:16] not in (b"mntr", b"scnr", b"spac", b"prtr")
            or data[16:20] != b"RGB "):
        raise UnsupportedMatrixProfile("Expected a reviewed RGB ICC profile")
    if data[20:24] != b"XYZ ":
        raise UnsupportedMatrixProfile("Lab PCS ICC profiles are outside the reviewed exact-arithmetic contract")
    if data[36:40] != b"acsp" or struct.unpack_from(">3i", data, 68) != D50:
        raise UnsupportedMatrixProfile("Expected a D50-illuminant ICC profile")
    tags = icc_tag_directory(data)
    allowed = {b"rXYZ", b"gXYZ", b"bXYZ", b"rTRC", b"gTRC", b"bTRC", b"wtpt",
               b"desc", b"cprt", b"chad", b"chrm", b"dmnd", b"dmdd", b"tech",
               b"view", b"vued", b"lumi", b"meas", b"meta", b"bkpt", b"targ",
               b"gamt", b"A2B0", b"A2B1", b"A2B2", b"B2A0", b"B2A1", b"B2A2"}
    if set(tags) - allowed:
        raise UnsupportedMatrixProfile("ICC profile has unreviewed transform or metadata tags")
    cls = data[12:16]
    if b"desc" not in tags or b"cprt" not in tags:
        raise UnsupportedMatrixProfile("ICC profile is missing required description or copyright tags")
    white = tags.get(b"wtpt", b"")
    allowed_whites = (D50, D65_MEDIA_WHITE) if cls in (b"mntr", b"scnr") else (D50,)
    if (len(white) != 20 or white[:4] != b"XYZ "
            or struct.unpack_from(">3i", white, 8) not in allowed_whites):
        raise UnsupportedMatrixProfile("Media white outside the reviewed relative-intent branch")
    black = tags.get(b"bkpt")
    if black is not None and (len(black) != 20 or black[:4] != b"XYZ "
                              or struct.unpack_from(">3i", black, 8) != (0, 0, 0)):
        raise UnsupportedMatrixProfile("Unreviewed media black point")
    has_bidir = b"A2B0" in tags and b"B2A0" in tags
    has_matrix = all(k in tags for k in (b"rXYZ", b"gXYZ", b"bXYZ", b"rTRC", b"gTRC", b"bTRC"))
    if cls in (b"spac", b"prtr") and not has_bidir:
        raise UnsupportedMatrixProfile("Color-space or output ICC profile requires A2B0 and B2A0")
    if cls == b"mntr":
        if data[8] == 4 and not (has_bidir or has_matrix):
            raise UnsupportedMatrixProfile("ICC v4 display profile requires A2B0+B2A0 or matrix/TRC tags")
        if data[8] == 2 and not (has_bidir or has_matrix):
            raise UnsupportedMatrixProfile("ICC v2 display profile requires A2B0+B2A0 or matrix/TRC tags")
    tag = tags.get(b"A2B1") if b"A2B1" in tags else tags.get(b"A2B0")
    if tag is None:
        raise UnsupportedMatrixProfile("Missing forward RGB LUT tag")
    return tag


def generate_rgb_lut_tables(profile):
    """Generate shared RGB8 tables independently for forward RGB->XYZ LUT profiles."""
    tag = rgb_lut_profile_tag(profile)
    sig = tag[:4]
    if sig == b"mft2":
        if len(tag) < 52 or tag[4:8] != bytes(4) or tag[8:10] != b"\x03\x03" or tag[11] != 0:
            raise UnsupportedMatrixProfile("Invalid mft2 RGB->XYZ header")
        grid_points = tag[10]
        in_cnt, out_cnt = struct.unpack_from(">HH", tag, 48)
        if not (2 <= grid_points <= 40 and 2 <= in_cnt < 8192 and 2 <= out_cnt <= 4096):
            raise UnsupportedMatrixProfile("mft2 table counts outside reviewed bounds")
        try:
            raw_in, clut, raw_out = read_mft2_tables(tag, 3, grid_points, in_cnt, out_cnt)
        except ValueError as error:
            raise UnsupportedMatrixProfile(str(error)) from error
        source = tuple(v for c in range(3)
                       for v in sampled_input_curve(raw_in[c * in_cnt:(c + 1) * in_cnt]))
        out_1024 = tuple(mft2_output_curve(raw_out[c * out_cnt:(c + 1) * out_cnt])
                         for c in range(3))
        grid = _build_rgb_clut_grid((grid_points, grid_points, grid_points), clut, out_1024, precision=2)
    elif sig == b"mft1":
        if len(tag) < 48 or tag[4:8] != bytes(4) or tag[8:10] != b"\x03\x03" or tag[11] != 0:
            raise UnsupportedMatrixProfile("Invalid mft1 RGB->XYZ header")
        grid_points = tag[10]
        if not 2 <= grid_points <= 40:
            raise UnsupportedMatrixProfile("mft1 CLUT grid outside reviewed bounds")
        clut_len = 3 * (grid_points ** 3)
        if len(tag) != 48 + 768 + clut_len + 768:
            raise UnsupportedMatrixProfile("Unexpected mft1 payload length")
        raw_in = tag[48:48 + 768]
        clut = tag[48 + 768:48 + 768 + clut_len]
        raw_out = tag[48 + 768 + clut_len:]
        source = tuple(b * 257 for b in raw_in)
        out_1024 = tuple(mft1_output_curve(raw_out[c * 256:(c + 1) * 256]) for c in range(3))
        grid = _build_rgb_clut_grid((grid_points, grid_points, grid_points), clut, out_1024, precision=1)
    elif sig == b"mAB ":
        if profile[8] != 4 or len(tag) < 32 or tag[4:8] != bytes(4) or tag[8:12] != b"\x03\x03\x00\x00":
            raise UnsupportedMatrixProfile("Invalid ICC v4 lutAToB header")
        b_off, mat_off, m_off, clut_off, a_off = struct.unpack_from(">5I", tag, 12)
        if mat_off != 0 or m_off != 0 or b_off == 0 or clut_off == 0 or a_off == 0:
            raise UnsupportedMatrixProfile("ICC lutAToB configuration outside reviewed A-CLUT-B branch")
        a_curves = _parse_mab_curves(tag, a_off, 3, output=False)
        b_curves = _parse_mab_curves(tag, b_off, 3, output=True)
        if clut_off % 4 or clut_off + 20 > len(tag):
            raise UnsupportedMatrixProfile("Invalid ICC lutAToB CLUT offset")
        g0, g1, g2 = tag[clut_off:clut_off + 3]
        precision = tag[clut_off + 16]
        if (tag[clut_off + 3:clut_off + 16] != bytes(13)
                or tag[clut_off + 17:clut_off + 20] != bytes(3)
                or precision not in (1, 2)
                or any(not 2 <= g <= 40 for g in (g0, g1, g2))
                or g0 * g1 * g2 > 65536):
            raise UnsupportedMatrixProfile("Invalid ICC lutAToB CLUT header")
        nodes = g0 * g1 * g2 * 3
        clut_end = clut_off + 20 + nodes * precision
        if clut_end > len(tag):
            raise UnsupportedMatrixProfile("Truncated ICC lutAToB CLUT payload")
        clut = (tag[clut_off + 20:clut_end] if precision == 1
                else struct.unpack_from(f">{nodes}H", tag, clut_off + 20))
        source = tuple(v for curve in a_curves for v in curve)
        grid = _build_rgb_clut_grid((g0, g1, g2), clut, b_curves, precision=precision)
    else:
        raise UnsupportedMatrixProfile("Unreviewed forward RGB LUT tag type")
    target = srgb_output_curve()
    expected = RGB_LUT_GRID_SHA.get(sha(profile))
    if expected is not None and _table_hash(grid) != expected:
        raise ValueError("Generated RGB LUT ICC grid differs from the native reference")
    return source, grid, target


@lru_cache(maxsize=4)
def generated_transform(profile):
    try:
        if profile[16:20] == b"GRAY":
            tables = generate_gray_tables(profile)
        else:
            tags = icc_tag_directory(profile)
            tables = (generate_rgb_lut_tables(profile)
                      if (b"A2B1" in tags or b"A2B0" in tags)
                      else generate_matrix_tables(profile))
    except UnsupportedMatrixProfile:
        return None
    return lru_cache(maxsize=32768)(Rgb8Replay(tables).convert)


def transform_for_profile(profile):
    if not isinstance(profile, bytes) or not profile:
        raise ValueError("Invalid embedded wallpaper ICC profile")
    digest = sha(profile)
    if profile[16:20] == b"GRAY":
        # Supplemental receipts contain RGB-input tables only.
        return generated_transform(profile) if len(profile) <= 1024 * 1024 else None
    if digest in GENERATED_SOURCE_SHA or digest in RGB_LUT_GRID_SHA:
        # The independently generated tables are already fully measured for
        # these profiles; don't read or prefer an obsolete private receipt.
        transform = generated_transform(profile)
        if transform is None:
            raise ValueError("Measured ICC profile rejected by the independent generator")
        return transform
    full = read_full_bundle()
    if full is not None:
        entry = full_bundle_entries(full).get(digest)
        if entry is not None:
            _, packed = entry
            values = struct.unpack(f">{TABLE_WORDS}H", packed)
            tables = values[:768], values[768:768 + 98304], values[768 + 98304:]
            return lru_cache(maxsize=32768)(Rgb8Replay(tables).convert)
    # Other profiles may use the independently reconstructed matrix branch.
    # A verified supplemental table is data for this same executor, never
    # a second algorithm. Unsupported profiles are explicit failures.
    if len(profile) <= 1024 * 1024:
        return generated_transform(profile)
    return None
