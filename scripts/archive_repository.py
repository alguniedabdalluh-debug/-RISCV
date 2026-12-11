#!/usr/bin/env python3
"""Create a UTF-8-safe ZIP of all tracked repository files."""
from __future__ import annotations

import argparse
import hashlib
import subprocess
import zipfile
from pathlib import Path


def tracked_paths(root: Path) -> list[str]:
    raw = subprocess.run(
        ["git", "ls-files", "-z"], cwd=root, check=True, stdout=subprocess.PIPE
    ).stdout
    return [item.decode("utf-8") for item in raw.split(b"\0") if item]


def create_archive(root: Path, output: Path, paths: list[str]) -> str:
    output.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(output, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for rel in sorted(paths):
            source = root / rel
            if not source.is_file():
                raise FileNotFoundError(f"tracked file is missing: {rel}")
            # Normalize ZIP metadata so identical tracked content yields identical bytes.
            info = zipfile.ZipInfo(rel, date_time=(2026, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = (0o100644 & 0xFFFF) << 16
            archive.writestr(info, source.read_bytes(), compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
    digest = hashlib.sha256(output.read_bytes()).hexdigest()
    output.with_suffix(output.suffix + ".sha256").write_text(
        f"{digest}  {output.name}\n", encoding="ascii"
    )
    return digest


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=Path.cwd())
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    root = args.root.resolve()
    output = args.output.resolve()
    paths = tracked_paths(root)
    digest = create_archive(root, output, paths)
    print(f"PASS source archive: {len(paths)} tracked files")
    print(f"SHA256 {digest}  {output}")


if __name__ == "__main__":
    main()
