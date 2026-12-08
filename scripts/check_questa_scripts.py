#!/usr/bin/env python3
"""Static consistency checks for the repository's Questa DO scripts.

This does not execute Questa or prove simulator compatibility. It verifies
that scripts are self-contained from the repository-root working directory,
their source/firmware paths exist, and the aggregate runner isolates tests.
"""
from pathlib import Path
import re
import shlex
import sys

ROOT = Path(__file__).resolve().parents[1]
SCRIPT_DIR = ROOT / "quartus_simulation" / "sim" / "questa"
SCRIPTS = [
    "run_all.do",
    "run_i2c.do",
    "run_integration.do",
    "run_core_smoke.do",
    "run_fpga_demo.do",
]
EXPECTED_TOPS = {
    "run_i2c.do": ("tb_i2c_master_mmio", "tb/tb_i2c_master_mmio.sv", "PASS I2C MMIO master:"),
    "run_integration.do": ("tb_rv32_mmio_i2c_demo_top", "tb/tb_rv32_mmio_i2c_demo_top.sv", "PASS RV32 MMIO/I2C integration:"),
    "run_core_smoke.do": ("tb_top", "tb/tb_top.sv", "PASS: RV32IM/Zicsr directed smoke test"),
    "run_fpga_demo.do": ("tb_fpga_demo_top", "tb/tb_fpga_demo_top.sv", "PASS FPGA compact demo:"),
}
errors = []

def fail(message: str) -> None:
    errors.append(message)

def logical_commands(source: str):
    pending = ""
    for raw in source.splitlines():
        line = raw.rstrip()
        if pending:
            pending += line.lstrip()
        else:
            pending = line
        if pending.endswith("\\"):
            pending = pending[:-1] + " "
            continue
        yield pending.strip()
        pending = ""
    if pending:
        yield pending.strip()

for name in SCRIPTS:
    path = SCRIPT_DIR / name
    if not path.is_file():
        fail(f"missing script: {path.relative_to(ROOT)}")
        continue
    source = path.read_text(encoding="utf-8")
    for required in ("file mkdir build", "transcript file build/", "onerror", "onbreak", "quit"):
        if required not in source:
            fail(f"{name}: missing required command/text: {required}")

    if name == "run_all.do":
        for required in ("exec vsim -c -do", "catch", "quit -code 1"):
            if required not in source:
                fail(f"run_all.do: missing process-isolation/error-check command: {required}")
        for child in ("run_i2c.do", "run_integration.do", "run_core_smoke.do", "run_fpga_demo.do"):
            if child not in source:
                fail(f"run_all.do: missing child script {child}")
        continue

    for required in ("run -all", "vsim -wlf build/", "onElabError", "onfinish final", "transcript file \"\"", "regexp -nocase", "PASS"):
        if required not in source:
            fail(f"{name}: missing required command/text: {required}")

    for command in logical_commands(source):
        if not command.startswith("vlog "):
            continue
        try:
            tokens = shlex.split(command)
        except ValueError as exc:
            fail(f"{name}: cannot parse vlog command: {exc}")
            continue
        skip_next = False
        for token in tokens[1:]:
            if skip_next:
                skip_next = False
                continue
            if token == "-work":
                skip_next = True
                continue
            if token.startswith("-") or token == "work":
                continue
            if token.endswith((".sv", ".v")) and not (ROOT / token).is_file():
                fail(f"{name}: vlog source does not exist: {token}")

    for referenced in re.findall(r"(?<![A-Za-z0-9_])(?:rtl|tb|firmware)/[A-Za-z0-9_./-]+\.(?:sv|hex)", source):
        if not (ROOT / referenced).is_file():
            fail(f"{name}: referenced project file does not exist: {referenced}")

for name, (top, tb_path, pass_marker) in EXPECTED_TOPS.items():
    source = (SCRIPT_DIR / name).read_text(encoding="utf-8") if (SCRIPT_DIR / name).is_file() else ""
    if f"work.{top}" not in source:
        fail(f"{name}: expected elaborated top work.{top} not found")
    tb_source = ROOT / tb_path
    if not tb_source.is_file():
        fail(f"{name}: testbench source missing: {tb_path}")
    else:
        tb_text = tb_source.read_text(encoding="utf-8")
        if not re.search(rf"\bmodule\s+{re.escape(top)}\b", tb_text):
            fail(f"{name}: expected testbench module {top} missing from {tb_path}")
        if pass_marker not in tb_text:
            fail(f"{name}: expected self-checking PASS marker missing from {tb_path}")

if errors:
    print("FAIL Questa script static validation")
    for error in errors:
        print(f" - {error}")
    sys.exit(1)

print(f"PASS Questa script static validation: {len(SCRIPTS)} DO files, source paths, firmware paths, testbench tops, and isolated aggregate runner")
print("NOTE: This is static validation only; run Questa separately for simulator evidence.")
