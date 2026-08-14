#!/usr/bin/env python3
"""Write a solid-color PNG wallpaper from an RRGGBB hex color (stdlib only)."""

from __future__ import annotations

import struct
import sys
import zlib


def png_chunk(tag: bytes, data: bytes) -> bytes:
    return (
        struct.pack(">I", len(data))
        + tag
        + data
        + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    )


def write_solid_png(path: str, width: int, height: int, red: int, green: int, blue: int) -> None:
    raw = b"".join(b"\x00" + bytes([red, green, blue]) * width for _ in range(height))
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    png = b"".join(
        (
            b"\x89PNG\r\n\x1a\n",
            png_chunk(b"IHDR", ihdr),
            png_chunk(b"IDAT", zlib.compress(raw, 9)),
            png_chunk(b"IEND", b""),
        )
    )
    with open(path, "wb") as handle:
        handle.write(png)


def main() -> int:
    if len(sys.argv) != 5:
        print(
            f"Usage: {sys.argv[0]} <out.png> <RRGGBB> <width> <height>",
            file=sys.stderr,
        )
        return 2
    path, hex_color, width_s, height_s = sys.argv[1:]
    value = hex_color.removeprefix("#")
    if len(value) != 6 or any(ch not in "0123456789abcdefABCDEF" for ch in value):
        print(f"Invalid hex color: {hex_color}", file=sys.stderr)
        return 2
    try:
        width = int(width_s)
        height = int(height_s)
    except ValueError:
        print("Width and height must be integers", file=sys.stderr)
        return 2
    if width < 1 or height < 1 or width * height > 16_000_000:
        print("Unsupported wallpaper dimensions", file=sys.stderr)
        return 2
    red = int(value[0:2], 16)
    green = int(value[2:4], 16)
    blue = int(value[4:6], 16)
    write_solid_png(path, width, height, red, green, blue)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
