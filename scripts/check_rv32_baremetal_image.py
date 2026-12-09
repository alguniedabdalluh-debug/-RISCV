#!/usr/bin/env python3
"""Guard the RV32IM firmware ISA, ELF target and physical memory image limits."""
from __future__ import annotations
import argparse
from pathlib import Path
import re
import sys


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--elf-info", type=Path, required=True)
    parser.add_argument("--disassembly", type=Path, required=True)
    parser.add_argument("--imem", type=Path, required=True)
    parser.add_argument("--dmem", type=Path, required=True)
    args = parser.parse_args()

    header = args.elf_info.read_text(encoding="utf-8", errors="replace")
    disasm = args.disassembly.read_text(encoding="utf-8", errors="replace")
    if not re.search(r"Class:\s+ELF32", header):
        raise SystemExit("ERROR: output ELF is not ELF32")
    if not re.search(r"Machine:\s+RISC-V", header, re.IGNORECASE):
        raise SystemExit("ERROR: output ELF machine is not RISC-V")
    if not re.search(r"Entry point address:\s+0x0*80000000\b", header, re.IGNORECASE):
        raise SystemExit("ERROR: ELF entry point is not 0x80000000")

    mnemonics = set(re.findall(r"\b(?:mul|divu|remu)\b", disasm))
    missing = {"mul", "divu", "remu"} - mnemonics
    if missing:
        raise SystemExit("ERROR: expected RV32M operations absent from disassembly: " + ", ".join(sorted(missing)))

    imem_words = [line.strip() for line in args.imem.read_text().splitlines() if line.strip()]
    dmem_words = [line.strip() for line in args.dmem.read_text().splitlines() if line.strip()]
    if len(imem_words) != 128:
        raise SystemExit(f"ERROR: IMEM image has {len(imem_words)} words; expected 128")
    if len(dmem_words) != 64:
        raise SystemExit(f"ERROR: DMEM image has {len(dmem_words)} words; expected 64")
    for label, words in (("IMEM", imem_words), ("DMEM", dmem_words)):
        if any(not re.fullmatch(r"[0-9a-fA-F]{8}", word) for word in words):
            raise SystemExit(f"ERROR: {label} image contains a malformed 32-bit word")

    print("PASS RV32 bare-metal image audit: ELF32/RISC-V, entry=0x80000000, MUL/DIVU/REMU, IMEM=128 words, DMEM=64 words")
    return 0


if __name__ == "__main__":
    sys.exit(main())
