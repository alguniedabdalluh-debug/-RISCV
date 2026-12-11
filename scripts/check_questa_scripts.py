#!/usr/bin/env python3
"""Static consistency checks for the repository's Questa DO scripts.

This checker does not execute Questa. It verifies each test's explicit RTL
compile dependency set, testbench/top pairing, firmware/source paths, clean
test-specific work-library isolation, and aggregate process orchestration.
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
    "run_i2c_filter.do",
    "run_integration.do",
    "run_core_smoke.do",
    "run_fpga_demo.do",
]
EXPECTED_TOPS = {
    "run_i2c.do": (
        "tb_i2c_master_mmio",
        "tb/tb_i2c_master_mmio.sv",
        "PASS I2C MMIO master:",
    ),
    "run_i2c_filter.do": (
        "tb_i2c_input_filter",
        "tb/tb_i2c_input_filter.sv",
        "PASS I2C input filter:",
    ),
    "run_integration.do": (
        "tb_rv32_mmio_i2c_demo_top",
        "tb/tb_rv32_mmio_i2c_demo_top.sv",
        "PASS RV32 MMIO/I2C integration:",
    ),
    "run_core_smoke.do": (
        "tb_top",
        "tb/tb_top.sv",
        "PASS: RV32IM/Zicsr directed smoke test",
    ),
    "run_fpga_demo.do": (
        "tb_fpga_demo_top",
        "tb/tb_fpga_demo_top.sv",
        "PASS FPGA compact demo:",
    ),
}
# Explicit dependency closure for the modules instantiated by each test top.
# Keeping this map independent from the DO files is what lets the checker
# detect a missing source (e.g. uart_mmio.sv) instead of trusting the script.
EXPECTED_RTL = {
    "run_i2c.do": {
        "rtl/i2c_master_mmio.sv",
    },
    "run_i2c_filter.do": {
        "rtl/i2c_master_mmio.sv",
    },
    "run_integration.do": {
        "rtl/rv32m_booth_radix4.sv",
        "rtl/rv32im_zicsr_singlecycle_core.sv",
        "rtl/i2c_master_mmio.sv",
        "rtl/uart_mmio.sv",
        "rtl/rv32_mmio_i2c_demo_top.sv",
        "tb/i2c_sensor_register_bfm.sv",
    },
    "run_core_smoke.do": {
        "rtl/rv32m_booth_radix4.sv",
        "rtl/rv32im_zicsr_singlecycle_core.sv",
        "tb/rv32_retirement_trace_monitor.sv",
    },
    "run_fpga_demo.do": {
        "rtl/rv32m_booth_radix4.sv",
        "rtl/rv32im_zicsr_singlecycle_core.sv",
        "rtl/rv32_fpga_demo_top.sv",
    },
}
EXPECTED_WORK_LIBS = {
    "run_i2c.do": "build/questa_work_i2c",
    "run_i2c_filter.do": "build/questa_work_i2c_filter",
    "run_integration.do": "build/questa_work_integration",
    "run_core_smoke.do": "build/questa_work_core_smoke",
    "run_fpga_demo.do": "build/questa_work_fpga_demo",
}

errors = []


def fail(message: str) -> None:
    errors.append(message)


def logical_commands(source: str):
    """Join Tcl backslash-continued lines before inspecting vlog commands."""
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
        for child in ("run_i2c.do", "run_i2c_filter.do", "run_integration.do", "run_core_smoke.do", "run_fpga_demo.do"):
            if child not in source:
                fail(f"run_all.do: missing child script {child}")
        continue

    for required in (
        "run -all",
        "vsim -wlf build/",
        "onElabError",
        "onfinish final",
        'transcript file ""',
        "regexp -nocase",
        "PASS",
    ):
        if required not in source:
            fail(f"{name}: missing required command/text: {required}")

    expected_lib = EXPECTED_WORK_LIBS[name]
    if f"set work_lib {expected_lib}" not in source:
        fail(f"{name}: expected private work library {expected_lib} is not configured")
    for required in ("file delete -force $work_lib", "vlib $work_lib", "-work $work_lib"):
        if required not in source:
            fail(f"{name}: missing clean isolated-library command: {required}")
    if re.search(r"(?m)^if \{!?\[file exists work\]\}", source) or re.search(
        r"(?m)^vlog .*?-work work(?:\s|$)", source
    ):
        fail(f"{name}: shared global work library is still used")

    top, tb_path, pass_marker = EXPECTED_TOPS[name]
    if f"$work_lib.{top}" not in source:
        fail(f"{name}: expected elaborated top $work_lib.{top} not found")
    if re.search(r"(?m)^vsim\s+[^\n]*\bwork\.", source):
        fail(f"{name}: vsim elaborates from shared global work instead of its private library")
    if not re.search(r"(?m)^vsim\s+-wlf\s+build/[^\s]+\s+[^\n]*\$work_lib\.", source):
        fail(f"{name}: vsim must write a test-specific WLF and elaborate from the private library")
    if pass_marker not in source:
        fail(f"{name}: expected PASS marker is missing from the DO script")

    compiled_sources = set()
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
            if token.startswith("-") or token == "$work_lib":
                continue
            if token.endswith((".sv", ".v")):
                compiled_sources.add(token)
                if not (ROOT / token).is_file():
                    fail(f"{name}: vlog source does not exist: {token}")

    for dependency in sorted(EXPECTED_RTL[name]):
        if dependency not in compiled_sources:
            fail(f"{name}: required RTL dependency is not compiled: {dependency}")
    if tb_path not in compiled_sources:
        fail(f"{name}: testbench is not included in the vlog source list: {tb_path}")

    for referenced in re.findall(
        r"(?<![A-Za-z0-9_])(?:rtl|tb|firmware)/[A-Za-z0-9_./-]+\.(?:sv|hex)",
        source,
    ):
        if not (ROOT / referenced).is_file():
            fail(f"{name}: referenced project file does not exist: {referenced}")

    tb_file = ROOT / tb_path
    if not tb_file.is_file():
        fail(f"{name}: testbench source missing: {tb_path}")
    else:
        tb_text = tb_file.read_text(encoding="utf-8")
        if not re.search(rf"\bmodule\s+{re.escape(top)}\b", tb_text):
            fail(f"{name}: expected testbench module {top} missing from {tb_path}")
        if pass_marker not in tb_text:
            fail(f"{name}: expected self-checking PASS marker missing from {tb_path}")

if errors:
    print("FAIL Questa script static validation")
    for error in errors:
        print(f" - {error}")
    sys.exit(1)

print(
    "PASS Questa script static validation: "
    f"{len(SCRIPTS)} DO files, independent RTL dependency closure, "
    "testbench/top pairing, source/firmware paths, and clean isolated libraries"
)
print("NOTE: Static validation only; this does not invoke Questa or prove simulation results.")
