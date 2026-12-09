#!/usr/bin/env python3
"""Convert a little-endian RISC-V binary section into fixed-depth $readmemh words."""
from __future__ import annotations
import argparse
from pathlib import Path
import struct
import sys


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("binary", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--words", type=int, required=True)
    parser.add_argument("--fill", type=lambda x: int(x, 0), default=0)
    parser.add_argument("--require-aligned", action="store_true", help="reject non-word-aligned instruction images")
    args = parser.parse_args()

    if args.words <= 0:
        parser.error("--words must be positive")
    if not (0 <= args.fill <= 0xFFFFFFFF):
        parser.error("--fill must fit in 32 bits")

    raw = args.binary.read_bytes()
    if args.require_aligned and len(raw) % 4:
        raise SystemExit(f"ERROR: binary length {len(raw)} is not word aligned")
    if len(raw) % 4:
        raw += bytes(4 - (len(raw) % 4))
    if len(raw) > args.words * 4:
        raise SystemExit(
            f"ERROR: image is {len(raw)} bytes; capacity is {args.words * 4} bytes"
        )

    words = list(struct.unpack("<" + "I" * (len(raw) // 4), raw)) if raw else []
    words.extend([args.fill] * (args.words - len(words)))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text("".join(f"{word:08x}\n" for word in words), encoding="ascii")
    print(f"PASS HEX image: {args.output} ({len(raw)} payload bytes, {args.words} words)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
