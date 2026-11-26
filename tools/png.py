"""Minimal, dependency-free PNG decoder (Python 3 standard library only).

Supported subset (everything poppler's PNG writers emit):

* bit depth 8
* colour types 0 (grayscale, 1 channel), 2 (RGB, 3), 4 (gray+alpha, 2),
  6 (RGBA, 4)
* non-interlaced
* all five PNG scanline filters (None / Sub / Up / Average / Paeth)

Public API
----------
``load(path) -> PNG``          parse a PNG file
``parse(data) -> PNG``         parse PNG bytes
``decode(data) -> (w, h, channels, pixels)``   convenience wrapper
``PNG(width, height, channels)`` has ``.scanlines()`` (decompressed but still
filtered scanlines) and ``.pixels()`` (fully decoded, row-major bytes).

The decoder deliberately rejects unsupported files with ``PNGError`` instead
of guessing: a visual-regression tool must never silently compare the wrong
data.
"""

from __future__ import annotations

import struct
import zlib

SIGNATURE = b"\x89PNG\r\n\x1a\n"

# PNG colour type -> samples per pixel (only 8-bit non-palette types).
_CHANNELS = {0: 1, 2: 3, 4: 2, 6: 4}
class PNGError(ValueError):
    """Raised for unsupported or corrupt PNG input."""


class PNG:
    """A parsed, non-interlaced, 8-bit PNG image."""

    __slots__ = ("width", "height", "channels", "color_type", "idat",
                 "source", "_raw", "_pixels")

    def __init__(self, width, height, channels, color_type, idat, source="<bytes>"):
        self.width = width
        self.height = height
        self.channels = channels
        self.color_type = color_type
        self.idat = idat  # concatenated IDAT chunk payloads (zlib stream)
        self.source = source
        self._raw = None
        self._pixels = None

    # -- geometry ---------------------------------------------------------
    @property
    def stride(self):
        """Bytes per unfiltered scanline (no filter byte)."""
        return self.width * self.channels

    def __repr__(self):
        return (f"PNG({self.width}x{self.height}, channels={self.channels}, "
                f"source={self.source!r})")

    # -- data -------------------------------------------------------------
    def scanlines(self):
        """Decompressed scanline data: height x (stride + 1) bytes.

        Each scanline is prefixed by its filter byte, exactly as stored in the
        PNG datastream.  Used as a fast pixel-equality test: two PNGs with the
        same IHDR geometry and identical scanlines are guaranteed to decode to
        identical pixels (unfiltering is a pure function of the scanlines).
        """
        if self._raw is None:
            raw = zlib.decompress(self.idat)
            need = self.height * (self.stride + 1)
            if len(raw) < need:
                raise PNGError(
                    f"{self.source}: truncated image data: expected {need} "
                    f"bytes of scanlines, got {len(raw)}")
            self._raw = raw
        return self._raw

    def pixels(self):
        """Fully decoded pixel bytes (row-major, ``stride`` bytes per row)."""
        if self._pixels is None:
            self._pixels = _unfilter(self.scanlines(), self.width,
                                     self.height, self.channels, self.source)
        return self._pixels


# ---------------------------------------------------------------------------
# Parsing
# ---------------------------------------------------------------------------

def parse(data, source="<bytes>"):
    """Parse PNG bytes into a :class:`PNG` (image data is decompressed lazily)."""
    if len(data) < 8 or data[:8] != SIGNATURE:
        raise PNGError(f"{source}: not a PNG file (bad signature)")
    pos = 8
    end = len(data)
    idat = []
    ihdr = None
    saw_end = False
    while pos + 8 <= end:
        length, ctype = struct.unpack(">I4s", data[pos:pos + 8])
        pos += 8
        if length > end - pos - 4:
            raise PNGError(f"{source}: truncated {ctype!r} chunk")
        chunk = data[pos:pos + length]
        pos += length + 4  # skip CRC (not validated; see README)
        if ctype == b"IHDR":
            if ihdr is not None:
                raise PNGError(f"{source}: duplicate IHDR chunk")
            ihdr = _parse_ihdr(chunk, source)
        elif ctype == b"IDAT":
            idat.append(chunk)
        elif ctype == b"IEND":
            saw_end = True
            break
    if ihdr is None:
        raise PNGError(f"{source}: missing IHDR chunk")
    if not idat:
        raise PNGError(f"{source}: missing IDAT data")
    if not saw_end:
        raise PNGError(f"{source}: missing IEND chunk")
    return PNG(ihdr[0], ihdr[1], ihdr[2], ihdr[3], b"".join(idat), source)


def _parse_ihdr(chunk, source):
    if len(chunk) != 13:
        raise PNGError(f"{source}: malformed IHDR chunk")
    (width, height, bit_depth, color_type, compression,
     filter_method, interlace) = struct.unpack(">IIBBBBB", chunk)
    if width == 0 or height == 0:
        raise PNGError(f"{source}: zero image dimension {width}x{height}")
    if bit_depth != 8:
        raise PNGError(f"{source}: unsupported bit depth {bit_depth} (only 8)")
    if color_type not in _CHANNELS:
        raise PNGError(f"{source}: unsupported colour type {color_type}")
    if compression != 0 or filter_method != 0:
        raise PNGError(f"{source}: unsupported compression/filter method")
    if interlace != 0:
        raise PNGError(f"{source}: interlaced PNG is not supported")
    return width, height, _CHANNELS[color_type], color_type


def load(path):
    """Read and parse a PNG file from *path*."""
    try:
        with open(path, "rb") as fh:
            data = fh.read()
    except OSError as exc:
        raise PNGError(f"{path}: cannot read: {exc}") from exc
    return parse(data, source=str(path))


def decode(data, source="<bytes>"):
    """Decode PNG bytes to ``(width, height, channels, pixel_bytes)``."""
    img = parse(data, source=source)
    return img.width, img.height, img.channels, img.pixels()


# ---------------------------------------------------------------------------
# Scanline unfiltering
# ---------------------------------------------------------------------------

def _unfilter(raw, width, height, channels, source="<bytes>"):
    """Reconstruct pixel bytes from filtered scanlines (filters 0-4)."""
    stride = width * channels
    bpp = channels  # bytes per complete pixel (bit depth is always 8 here)
    need = height * (stride + 1)
    if len(raw) < need:
        raise PNGError(f"{source}: truncated scanlines")
    out = bytearray(height * stride)
    prev = bytes(stride)  # filter treats the row above the first as zero
    pos = 0
    for y in range(height):
        ftype = raw[pos]
        pos += 1
        cur = raw[pos:pos + stride]
        pos += stride
        row = bytearray(cur)
        if ftype == 0:                      # None
            pass
        elif ftype == 1:                    # Sub
            for i in range(bpp, stride):
                row[i] = (row[i] + row[i - bpp]) & 0xFF
        elif ftype == 2:                    # Up
            for i in range(stride):
                row[i] = (row[i] + prev[i]) & 0xFF
        elif ftype == 3:                    # Average
            for i in range(bpp):
                row[i] = (row[i] + (prev[i] >> 1)) & 0xFF
            for i in range(bpp, stride):
                row[i] = (row[i] + ((row[i - bpp] + prev[i]) >> 1)) & 0xFF
        elif ftype == 4:                    # Paeth
            for i in range(bpp):
                row[i] = (row[i] + prev[i]) & 0xFF
            for i in range(bpp, stride):
                a = row[i - bpp]
                b = prev[i]
                c = prev[i - bpp]
                p = a + b - c
                pa = p - a
                if pa < 0:
                    pa = -pa
                pb = p - b
                if pb < 0:
                    pb = -pb
                pc = p - c
                if pc < 0:
                    pc = -pc
                if pa <= pb and pa <= pc:
                    pred = a
                elif pb <= pc:
                    pred = b
                else:
                    pred = c
                row[i] = (row[i] + pred) & 0xFF
        else:
            raise PNGError(f"{source}: unknown filter type {ftype} "
                           f"on scanline {y}")
        out[y * stride:(y + 1) * stride] = row
        prev = row
    return bytes(out)
