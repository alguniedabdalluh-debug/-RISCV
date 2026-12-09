#!/usr/bin/env python3
"""Validate generated GCC PC-control firmware and fixed-size memory images."""
from __future__ import annotations
import argparse
from pathlib import Path
import re
p=argparse.ArgumentParser()
p.add_argument("--elf-info",type=Path,required=True);p.add_argument("--disassembly",type=Path,required=True)
p.add_argument("--imem",type=Path,required=True);p.add_argument("--dmem",type=Path,required=True)
p.add_argument("--imem-words",type=int,default=512);p.add_argument("--dmem-words",type=int,default=64)
a=p.parse_args();info=a.elf_info.read_text(errors="replace");dis=a.disassembly.read_text(errors="replace")
if not re.search(r"Class:\\s+ELF32",info):raise SystemExit("ERROR: PC-control firmware is not ELF32")
if not re.search(r"Machine:\\s+RISC-V",info,re.I):raise SystemExit("ERROR: ELF machine is not RISC-V")
if not re.search(r"Entry point address:\\s+0x0*80000000\\b",info,re.I):raise SystemExit("ERROR: ELF entry is not 0x80000000")
for sym in ("main","_start"):
    if f"<{sym}>:" not in dis:raise SystemExit(f"ERROR: missing {sym} symbol")
for name,path,count in (("IMEM",a.imem,a.imem_words),("DMEM",a.dmem,a.dmem_words)):
    words=[v.strip() for v in path.read_text().splitlines() if v.strip()]
    if len(words)!=count:raise SystemExit(f"ERROR: {name} has {len(words)} words, expected {count}")
    if any(not re.fullmatch(r"[0-9a-fA-F]{8}",v) for v in words):raise SystemExit(f"ERROR: malformed {name} word")
print(f"PASS PC-control GCC image audit: ELF32/RISC-V entry=0x80000000, IMEM={a.imem_words}, DMEM={a.dmem_words}")
