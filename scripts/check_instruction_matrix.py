#!/usr/bin/env python3
"""Guard the approved 54-instruction graduation-project profile."""
from __future__ import annotations

import csv
from collections import Counter
from pathlib import Path

EXPECTED = {
    "RV32I-selected": {
        "ADD", "SUB", "SLL", "SLT", "SLTU", "XOR", "SRL", "SRA", "OR", "AND",
        "ADDI", "SLTI", "SLTIU", "XORI", "ORI", "ANDI", "SLLI", "SRLI", "SRAI",
        "LB", "LH", "LW", "LBU", "LHU", "SB", "SH", "SW",
        "BEQ", "BNE", "BLT", "BGE", "BLTU", "BGEU", "JAL", "JALR",
        "LUI", "AUIPC", "ECALL", "EBREAK", "FENCE",
    },
    "RV32M": {"MUL", "MULH", "MULHSU", "MULHU", "DIV", "DIVU", "REM", "REMU"},
    "Zicsr": {"CSRRW", "CSRRS", "CSRRC", "CSRRWI", "CSRRSI", "CSRRCI"},
}


def load_rows(path: Path) -> list[dict[str, str]]:
    text = path.read_text(encoding="utf-8-sig")
    lines = text.splitlines()
    # Some spreadsheet-backed repository viewers prepend this display marker
    # to CSV content. Ignore it when present; ordinary CSV starts at line 1.
    if lines and lines[0].startswith("<PARSED TEXT FOR SHEET:"):
        lines = lines[2:]
    reader = csv.DictReader(lines)
    required = {
        "index", "group", "type", "instruction",
        "architectural_operation", "commit_timing", "test_focus", "notes",
    }
    if reader.fieldnames is None or set(reader.fieldnames) != required:
        raise ValueError(f"Unexpected ISA matrix header: {reader.fieldnames!r}")
    rows = list(reader)
    for row_number, row in enumerate(rows, start=2):
        if None in row or any(value is None for value in row.values()):
            raise ValueError(f"Malformed CSV row {row_number}: {row!r}")
    return rows


def main() -> int:
    matrix = Path("docs/INSTRUCTION_MATRIX_54.csv")
    rows = load_rows(matrix)
    if len(rows) != 54:
        raise AssertionError(f"Expected exactly 54 ISA rows, found {len(rows)}")

    indices = [int(row["index"]) for row in rows]
    if indices != list(range(54)):
        raise AssertionError("Instruction matrix indices must be the unique sequence 0..53")

    actual: dict[str, set[str]] = {group: set() for group in EXPECTED}
    for row in rows:
        group = row["group"]
        mnemonic = row["instruction"].strip()
        if group not in actual:
            raise AssertionError(f"Unexpected ISA group {group!r} for {mnemonic}")
        if mnemonic in actual[group]:
            raise AssertionError(f"Duplicate instruction {mnemonic} in {group}")
        actual[group].add(mnemonic)

    if actual != EXPECTED:
        for group in EXPECTED:
            missing = sorted(EXPECTED[group] - actual[group])
            extra = sorted(actual[group] - EXPECTED[group])
            if missing or extra:
                raise AssertionError(f"{group}: missing={missing}, extra={extra}")

    counts = Counter(row["group"] for row in rows)
    if counts != Counter({"RV32I-selected": 40, "RV32M": 8, "Zicsr": 6}):
        raise AssertionError(f"Unexpected group counts: {counts}")
    all_names = {row["instruction"].strip() for row in rows}
    if "FENCE" not in all_names or "MRET" in all_names:
        raise AssertionError("FENCE must be included in RV32I; MRET remains outside the 54-instruction count")

    print("PASS: approved ISA matrix is exactly 54 unique instructions (40 RV32I including FENCE, 8 RV32M, 6 Zicsr); MRET outside the count")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:  # fail CI with a concise, actionable message
        raise SystemExit(f"FAIL: instruction matrix contract: {exc}")
