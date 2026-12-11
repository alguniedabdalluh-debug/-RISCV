#!/usr/bin/env python3
"""Integrity checks for the standalone Arabic-first RISC project library."""

from __future__ import annotations

import csv
import re
import sys
from collections import Counter
from pathlib import Path
from urllib.parse import unquote

ROOT = Path(".")
LIB = ROOT / "مشروع RISC"

REQUIRED_FILES = [
    "README.md",
    "01_تعريف_المشروع_والنطاق.md",
    "02_المعمارية_والواجهات.md",
    "03_التحقق_والمحاكاة_والنتائج.md",
    "04_مرجع_ISA_وسياسات_CSR.md",
    "05_مخاطر_FPGA_وخطة_الإكمال.md",
    "06_سجل_التدقيق_والقرارات.md",
    "07_المراجع_الرسمية_والمصادر.md",
    "مصفوفة_التعليمات_54.csv",
    "مصفوفة_التحقق.csv",
    "08_قرار_الذاكرة_المنطقية_المضغوطة.md",
    "09_I2C_MMIO_والتكامل_والحدود.md",
    "10_UART_MMIO_والتحقق.md",
]

# RTL/testbench files duplicated into the Arabic handoff folder must match
# the root source-of-truth byte-for-byte.
MIRRORED_SOURCE_FILES = [
    "rtl/rv32_mmio_i2c_demo_top.sv",
    "rtl/uart_mmio.sv",
    "tb/i2c_sensor_register_bfm.sv",
    "tb/tb_rv32_mmio_i2c_demo_top.sv",
    "tb/tb_uart_mmio.sv",
]


def csv_rows(path: Path) -> tuple[list[str], list[dict[str, str]]]:
    raw = path.read_text(encoding="utf-8-sig")
    lines = raw.splitlines()
    if lines and lines[0].startswith("<PARSED TEXT FOR SHEET:"):
        lines = lines[2:]
    reader = csv.DictReader(lines)
    if reader.fieldnames is None:
        raise AssertionError(f"{path}: missing CSV header")
    rows = list(reader)
    for index, row in enumerate(rows, start=2):
        if None in row or any(value is None for value in row.values()):
            raise AssertionError(f"{path}: malformed CSV row {index}: {row!r}")
    return reader.fieldnames, rows


def main() -> int:
    missing = [name for name in REQUIRED_FILES if not (LIB / name).is_file()]
    if missing:
        raise AssertionError(f"RISC library is missing required files: {missing}")

    # The library's instruction matrix must be an exact, clean copy of the
    # repository source-of-truth matrix (after stripping spreadsheet metadata).
    source_header, source_isa = csv_rows(ROOT / "docs/INSTRUCTION_MATRIX_54.csv")
    library_header, library_isa = csv_rows(LIB / "مصفوفة_التعليمات_54.csv")
    if source_header != library_header or source_isa != library_isa:
        raise AssertionError("RISC library instruction matrix has drifted from docs/INSTRUCTION_MATRIX_54.csv")
    if len(library_isa) != 54:
        raise AssertionError(f"RISC library must contain exactly 54 instruction rows, found {len(library_isa)}")
    counts = Counter(row["group"] for row in library_isa)
    if counts != Counter({"RV32I-selected": 40, "RV32M": 8, "Zicsr": 6}):
        raise AssertionError(f"RISC library instruction group counts mismatch: {counts}")

    # Validation matrix is kept byte-for-byte equivalent at the parsed CSV
    # field level, so test status/evidence does not silently become stale.
    source_header, source_validation = csv_rows(ROOT / "docs/VALIDATION_TEST_MATRIX.csv")
    library_header, library_validation = csv_rows(LIB / "مصفوفة_التحقق.csv")
    if source_header != library_header or source_validation != library_validation:
        raise AssertionError("RISC library validation matrix has drifted from docs/VALIDATION_TEST_MATRIX.csv")
    if len(library_validation) < 80:
        raise AssertionError(f"Expected at least 80 validation rows, found {len(library_validation)}")

    # Verify duplicated RTL/testbench files are exactly synchronized.
    for relative_path in MIRRORED_SOURCE_FILES:
        source_path = ROOT / relative_path
        library_path = LIB / "03_RTL_والتنفيذ" / relative_path
        if not source_path.is_file():
            raise AssertionError(f"Missing repository RTL/test source: {relative_path}")
        if not library_path.is_file():
            raise AssertionError(f"RISC library is missing mirrored RTL/test source: {relative_path}")
        if source_path.read_bytes() != library_path.read_bytes():
            raise AssertionError(
                f"RISC library RTL/test source has drifted from {relative_path}"
            )

    # Verify internal links in the library index resolve to repository files.
    readme = (LIB / "README.md").read_text(encoding="utf-8")
    for target in re.findall(r"\]\(([^)]+)\)", readme):
        if target.startswith(("http://", "https://", "mailto:", "#")):
            continue
        target = unquote(target.split("#", 1)[0].split("?", 1)[0])
        if not target:
            continue
        resolved = (LIB / target).resolve()
        if not resolved.is_file():
            raise AssertionError(f"Broken internal link in RISC library README: {target}")

    print(
        "PASS: RISC project library integrity: "
        f"{len(REQUIRED_FILES)} files, 54 instructions (40 RV32I incl. FENCE + 8 RV32M + 6 Zicsr), "
        f"{len(library_validation)} validation rows, source CSV copies synchronized, "
        f"{len(MIRRORED_SOURCE_FILES)} RTL/test copies byte-synchronized, "
        "and all internal README links resolve"
    )
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print(f"FAIL: RISC project library integrity: {exc}", file=sys.stderr)
        raise SystemExit(1)
