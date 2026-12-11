#!/usr/bin/env python3
"""Static preflight for both board-neutral Quartus project revisions.

This checker validates QPF/QSF source and ROM paths. It does not execute
Quartus, prove successful Analysis & Synthesis, estimate resources, or prove
that a selected FPGA can meet timing.
"""
from __future__ import annotations

import shlex
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ERRORS: list[str] = []


def fail(message: str) -> None:
    ERRORS.append(message)


def parse_qsf(path: Path) -> list[list[str]]:
    commands: list[list[str]] = []
    for number, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        try:
            commands.append(shlex.split(line))
        except ValueError as exc:
            fail(f"{path.relative_to(ROOT)}:{number}: invalid QSF syntax: {exc}")
    return commands


def assignment(commands: list[list[str]], command: str, name: str) -> list[str]:
    matches: list[str] = []
    for tokens in commands:
        if len(tokens) >= 4 and tokens[:3] == [command, "-name", name]:
            matches.append(tokens[3])
    return matches


def resolve(project_dir: Path, value: str) -> Path:
    return (project_dir / value).resolve()


def check_project(
    label: str,
    qpf_rel: str,
    qsf_rel: str,
    expected_top: str,
    expected_sources: set[str],
    expected_hex: str,
    expected_imem_parameter: str | None,
) -> None:
    qpf = ROOT / qpf_rel
    qsf = ROOT / qsf_rel
    if not qpf.is_file():
        fail(f"{label}: missing QPF: {qpf_rel}")
    if not qsf.is_file():
        fail(f"{label}: missing QSF: {qsf_rel}")
        return

    project_dir = qsf.parent
    commands = parse_qsf(qsf)
    tops = assignment(commands, "set_global_assignment", "TOP_LEVEL_ENTITY")
    if tops != [expected_top]:
        fail(f"{label}: expected TOP_LEVEL_ENTITY={expected_top}; got {tops}")

    sources = assignment(commands, "set_global_assignment", "SYSTEMVERILOG_FILE")
    if set(sources) != expected_sources or len(sources) != len(expected_sources):
        fail(f"{label}: SystemVerilog source list mismatch: {sources}")
    for rel in sources:
        if not resolve(project_dir, rel).is_file():
            fail(f"{label}: missing RTL source {rel} (relative to QSF directory)")

    hex_files = assignment(commands, "set_global_assignment", "HEX_FILE")
    if expected_hex not in hex_files:
        fail(f"{label}: missing expected HEX_FILE assignment {expected_hex}")
    for rel in hex_files:
        if not resolve(project_dir, rel).is_file():
            fail(f"{label}: HEX_FILE path does not resolve: {rel}")

    if expected_imem_parameter is not None:
        params = assignment(commands, "set_parameter", "IMEM_INIT_FILE")
        if params != [expected_imem_parameter]:
            fail(f"{label}: expected IMEM_INIT_FILE={expected_imem_parameter}; got {params}")
        if not resolve(project_dir, expected_imem_parameter).is_file():
            fail(f"{label}: IMEM_INIT_FILE does not resolve: {expected_imem_parameter}")
        if hex_files and resolve(project_dir, expected_imem_parameter) != resolve(project_dir, hex_files[0]):
            fail(f"{label}: IMEM_INIT_FILE and HEX_FILE refer to different files")

    # Board-neutral projects intentionally omit device, pins, I/O standards and SDC.
    forbidden = ("DEVICE", "PIN", "IO_STANDARD", "SDC_FILE", "FMAX_REQUIREMENT")
    present = [name for name in forbidden if assignment(commands, "set_global_assignment", name)]
    if present:
        fail(f"{label}: expected board-neutral QSF but found physical assignments {present}")


check_project(
    "compact FPGA demo",
    "RISCV_FPGA_Demo.qpf",
    "RISCV_FPGA_Demo.qsf",
    "rv32_fpga_demo_top",
    {
        "rtl/rv32m_booth_radix4.sv",
        "rtl/rv32im_zicsr_singlecycle_core.sv",
        "rtl/rv32_fpga_demo_top.sv",
    },
    "firmware/demo.hex",
    None,
)
check_project(
    "CPU + I2C + UART demo",
    "quartus_simulation/quartus/RISCV_I2C_Demo.qpf",
    "quartus_simulation/quartus/RISCV_I2C_Demo.qsf",
    "rv32_mmio_i2c_demo_top",
    {
        "../../rtl/rv32m_booth_radix4.sv",
        "../../rtl/rv32im_zicsr_singlecycle_core.sv",
        "../../rtl/i2c_master_mmio.sv",
        "../../rtl/rv32_mmio_i2c_demo_top.sv",
        "../../rtl/uart_mmio.sv",
    },
    "../../firmware/i2c_mmio_demo.hex",
    "../../firmware/i2c_mmio_demo.hex",
)

if ERRORS:
    print("FAIL Quartus project static preflight")
    for error in ERRORS:
        print(f" - {error}")
    sys.exit(1)

print("PASS Quartus project static preflight: two QPF/QSF pairs")
print(" - compact demo: rv32_fpga_demo_top; 3 RTL files and firmware/demo.hex resolve")
print(" - I2C demo: rv32_mmio_i2c_demo_top; 5 RTL files resolve, including uart_mmio.sv")
print(" - HEX_FILE and IMEM_INIT_FILE resolve to the same I2C firmware image")
print("NOTE: static path validation only; no Quartus process or synthesis was run.")
print("NOTE: DEVICE, pins, I/O standards, and SDC remain intentionally unassigned.")
