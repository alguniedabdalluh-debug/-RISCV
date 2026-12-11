#!/usr/bin/env python3
"""Static preflight for board-neutral Quartus projects and the DE10-Lite target.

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


def check_de10_lite_project() -> None:
    label = "DE10-Lite board target"
    qpf = ROOT / "RISCV_DE10_LITE.qpf"
    qsf = ROOT / "RISCV_DE10_LITE.qsf"
    if not qpf.is_file():
        fail(f"{label}: missing RISCV_DE10_LITE.qpf")
    if not qsf.is_file():
        fail(f"{label}: missing RISCV_DE10_LITE.qsf")
        return

    commands = parse_qsf(qsf)
    tops = assignment(commands, "set_global_assignment", "TOP_LEVEL_ENTITY")
    devices = assignment(commands, "set_global_assignment", "DEVICE")
    if tops != ["rv32_de10_lite_top"]:
        fail(f"{label}: unexpected top-level entity {tops}")
    if devices != ["10M50DAF484C7G"]:
        fail(f"{label}: expected DEVICE=10M50DAF484C7G; got {devices}")

    expected_sources = {
        "rtl/rv32m_booth_radix4.sv",
        "rtl/rv32im_zicsr_singlecycle_core.sv",
        "rtl/i2c_master_mmio.sv",
        "rtl/uart_mmio.sv",
        "rtl/rv32_mmio_i2c_demo_top.sv",
        "rtl/rv32_de10_lite_top.sv",
    }
    sources = assignment(commands, "set_global_assignment", "SYSTEMVERILOG_FILE")
    if set(sources) != expected_sources or len(sources) != len(expected_sources):
        fail(f"{label}: SystemVerilog source list mismatch: {sources}")
    for rel in sources:
        if not (ROOT / rel).is_file():
            fail(f"{label}: missing source {rel}")

    hex_files = assignment(commands, "set_global_assignment", "HEX_FILE")
    params = assignment(commands, "set_parameter", "IMEM_INIT_FILE")
    words = assignment(commands, "set_parameter", "IMEM_INIT_WORDS")
    if hex_files != ["firmware/i2c_mmio_demo.hex"]:
        fail(f"{label}: unexpected HEX_FILE {hex_files}")
    if params != ["firmware/i2c_mmio_demo.hex"] or words != ["66"]:
        fail(f"{label}: firmware parameter mismatch: IMEM_INIT_FILE={params}, IMEM_INIT_WORDS={words}")
    if not (ROOT / "firmware/i2c_mmio_demo.hex").is_file():
        fail(f"{label}: firmware image missing")

    sdc_files = assignment(commands, "set_global_assignment", "SDC_FILE")
    if sdc_files != ["constraints/DE10_LITE.sdc"]:
        fail(f"{label}: unexpected SDC_FILE {sdc_files}")
    sdc = ROOT / "constraints/DE10_LITE.sdc"
    if not sdc.is_file():
        fail(f"{label}: SDC file missing")
    else:
        sdc_text = sdc.read_text(encoding="utf-8")
        for required in (
            "create_clock -name CLOCK_50 -period 20.000",
            "KEY0_N", "SW0", "ARDUINO_IO0", "ARDUINO_IO14", "ARDUINO_IO15",
        ):
            if required not in sdc_text:
                fail(f"{label}: SDC missing expected constraint text: {required}")

    locations: dict[str, str] = {}
    for tokens in commands:
        if tokens and tokens[0] == "set_location_assignment" and "-to" in tokens:
            target_index = tokens.index("-to")
            if target_index + 1 < len(tokens) and len(tokens) > 1:
                locations[tokens[target_index + 1]] = tokens[1]
    expected_locations = {
        "MAX10_CLK1_50": "PIN_P11",
        "KEY0_N": "PIN_B8",
        "SW0": "PIN_C10",
        "LEDR[0]": "PIN_A8", "LEDR[1]": "PIN_A9",
        "LEDR[2]": "PIN_A10", "LEDR[3]": "PIN_B10",
        "LEDR[4]": "PIN_D13", "LEDR[5]": "PIN_C13",
        "LEDR[6]": "PIN_E14", "LEDR[7]": "PIN_D14",
        "LEDR[8]": "PIN_A11", "LEDR[9]": "PIN_B11",
        "ARDUINO_IO0": "PIN_AB5", "ARDUINO_IO1": "PIN_AB6",
        "ARDUINO_IO14": "PIN_AB21", "ARDUINO_IO15": "PIN_AA20",
    }
    for port, pin in expected_locations.items():
        if locations.get(port) != pin:
            fail(f"{label}: {port} must map to {pin}; got {locations.get(port)}")
    if len(set(locations.values())) != len(locations):
        fail(f"{label}: duplicate physical pin assignments detected")

    standards = [
        tokens for tokens in commands
        if len(tokens) >= 6 and tokens[:3] == ["set_instance_assignment", "-name", "IO_STANDARD"]
    ]
    standard_ports = {tokens[-1] for tokens in standards if "-to" in tokens}
    for port in expected_locations:
        if port not in standard_ports:
            fail(f"{label}: missing explicit I/O standard for {port}")


    # Preserve synchronizer recognition for asynchronous FPGA pad inputs.
    synchronizer_requirements = {
        "rtl/rv32_mmio_i2c_demo_top.sv": ("ASYNC_REG = \"TRUE\"", "reset_release_sync"),
        "rtl/uart_mmio.sv": ("ASYNC_REG = \"TRUE\"", "rx_meta, rx_sync"),
        "rtl/i2c_master_mmio.sv": ("ASYNC_REG = \"TRUE\"", "scl_meta, scl_sync, sda_meta, sda_sync"),
        "rtl/rv32im_zicsr_singlecycle_core.sv": ("ASYNC_REG = \"TRUE\"", "ext_irq_meta,ext_irq_sync"),
    }
    for rel, (attribute, signals) in synchronizer_requirements.items():
        source = (ROOT / rel).read_text(encoding="utf-8")
        if attribute not in source or signals not in source:
            fail(f"{label}: missing FPGA synchronizer attribute/declaration in {rel}")


    i2c_rtl = (ROOT / "rtl/i2c_master_mmio.sv").read_text(encoding="utf-8")
    for token in ("INPUT_FILTER_CYCLES", "scl_filtered", "sda_filtered"):
        if token not in i2c_rtl:
            fail(f"{label}: I2C input filter implementation missing {token}")

    print("PASS Quartus DE10-Lite static preflight: device, 17 pin assignments, I/O standards, SDC, six RTL sources and firmware")
    print("NOTE: static QSF/SDC validation only; no Quartus synthesis, fitter, timing analysis or physical programming was run.")


check_de10_lite_project()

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
print("NOTE: the two generic Quartus projects remain board-neutral; the separate DE10-Lite target carries its own device, pin, I/O-standard and SDC assignments.")
