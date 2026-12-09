#!/usr/bin/env python3
"""Create a deterministic zero-filled fixed-depth $readmemh data image."""
from __future__ import annotations
import argparse
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument("output",type=Path);p.add_argument("--words",type=int,required=True);a=p.parse_args()
if a.words<=0:p.error("--words must be positive")
a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text("00000000\\n"*a.words,encoding="ascii")
print(f"PASS zero DMEM image: {a.output} ({a.words} words)")
