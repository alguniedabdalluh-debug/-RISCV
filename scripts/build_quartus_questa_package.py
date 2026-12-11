#!/usr/bin/env python3
"""Build a curated, UTF-8-safe RV32IM Quartus/Questa source + evidence ZIP."""
from __future__ import annotations

import argparse
import hashlib
import json
import zipfile
from pathlib import Path

ROOT_FILES = ["README.md", "RISCV_FPGA_Demo.qpf", "RISCV_FPGA_Demo.qsf", "RISCV_DE10_LITE.qpf", "RISCV_DE10_LITE.qsf", ".gitignore"]
DIRECTORIES = [".github/workflows", "rtl", "tb", "firmware", "formal", "constraints", "quartus_simulation", "مشروع RISC"]
FILES = [
    "scripts/check_instruction_matrix.py",
    "scripts/check_risc_library.py",
    "scripts/check_questa_scripts.py",
    "scripts/check_quartus_project.py",
    "scripts/check_rv32_baremetal_image.py",
    "scripts/check_pc_control_image.py",
    "scripts/make_i2c_mmio_demo.py",
    "scripts/make_uart_mmio_demo.py",
    "scripts/make_irq_concurrency_demo.py",
    "scripts/bin_to_memhex.py",
    "scripts/write_zero_memhex.py",
    "scripts/booth_reference_check.py",
    "scripts/retirement_reference_check.py",
    "scripts/archive_repository.py",
    "scripts/build_quartus_questa_package.py",
    "docs/APPROVED_FORM_REQUIREMENTS_2026-12-08.md",
    "docs/ARCHITECTURE_AND_INTERFACE.md",
    "docs/ARCHITECTURE_DIAGRAMS_AR.md",
    "docs/ISA_BASELINE.md",
    "docs/I2C_MMIO_INTERFACE.md",
    "docs/UART_MMIO_INTERFACE.md",
    "docs/CPU_UART_INTEGRATION.md",
    "docs/PC_CONTROL_PROTOCOL_V1.md",
    "docs/FPGA_DEMO_SYSTEM.md",
    "docs/ADR-002_ASYNC_MEMORY_FPGA_FEASIBILITY.md",
    "docs/ADR-003_COMPACT_ASYNC_LOGIC_MEMORIES.md",
    "docs/INSTRUCTION_MATRIX_54.csv",
    "docs/VALIDATION_TEST_MATRIX.csv",
    "docs/IMPLEMENTATION_STATUS.md",
    "docs/VERIFICATION_PLAN.md",
    "docs/VERIFICATION_RESULTS.md",
    "docs/QUESTA_FIX_CLOSEOUT_AR_2026-12-10.md",
    "docs/PROJECT_PROGRESS_AND_EXECUTION_PLAN_AR_2026-12-11.md",
    "docs/DEEP_AUDIT_2026-12-11.md",
    "docs/superpowers/specs/2026-12-11-quartus-questa-package.md",
    "docs/superpowers/plans/2026-12-11-rv32im-package-and-validation.md",
    "host/README.md",
    "host/rv32pc/__init__.py",
    "host/rv32pc/client.py",
    "host/rv32pc/cli.py",
    "host/rv32pc/protocol.py",
    "tests/pc_control/test_client.py",
    "tests/pc_control/test_protocol.py",
    "tests/test_package_builders.py",
]


def collect_files(root: Path, evidence_dir: Path | None) -> list[Path]:
    found: set[Path] = set()
    for rel in ROOT_FILES + FILES:
        path = root / rel
        if not path.is_file():
            raise FileNotFoundError(f"package input is missing: {rel}")
        found.add(path)
    for rel_dir in DIRECTORIES:
        directory = root / rel_dir
        if not directory.is_dir():
            raise FileNotFoundError(f"package directory is missing: {rel_dir}")
        for path in directory.rglob("*"):
            if path.is_file() and not any(part in {"__pycache__", ".git"} for part in path.parts):
                found.add(path)
    if evidence_dir is not None:
        if not evidence_dir.is_dir():
            raise FileNotFoundError(f"CI evidence directory is missing: {evidence_dir}")
        for path in evidence_dir.rglob("*"):
            if path.is_file():
                found.add(path)
    return sorted(found)


def build_package(root: Path, output: Path, evidence_dir: Path | None, head_sha: str) -> tuple[str, int]:
    files = collect_files(root, evidence_dir)
    output.parent.mkdir(parents=True, exist_ok=True)
    manifest: dict[str, object] = {
        "package": "RV32IM_QUARTUS_QUESTA_VERIFICATION_PACKAGE",
        "source_head": head_sha,
        "file_count": len(files) + 1,
        "evidence_included": evidence_dir is not None,
        "notes": [
            "Contains two generic board-neutral Quartus projects plus a DE10-Lite project targeting MAX 10 10M50DAF484C7G with board pin assignments and a 50 MHz SDC.",
            "The DE10-Lite I2C pins are open-drain; external 3.3 V pull-ups and attached-device electrical review are required.",
            "The SDC constrains the 50 MHz clock and asynchronous input synchronizers; external UART/I2C output delays remain to be reviewed for the actual connected hardware.",
            "Questa scripts are curated smoke/integration tests, including I2C input spike filtering; they are not a claim that Questa ran.",
            "CI evidence files included here are from the source_head workflow run when supplied.",
            "No Quartus synthesis, fitter, timing sign-off or physical FPGA programming is claimed by packaging alone.",
        ],
    }
    with zipfile.ZipFile(output, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for path in files:
            rel = path.relative_to(root) if path.is_relative_to(root) else Path("CI_EVIDENCE") / path.relative_to(evidence_dir)
            info = zipfile.ZipInfo(rel.as_posix(), date_time=(2026, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = (0o100644 & 0xFFFF) << 16
            archive.writestr(info, path.read_bytes(), compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
        manifest_info = zipfile.ZipInfo("PACKAGE_MANIFEST.json", date_time=(2026, 1, 1, 0, 0, 0))
        manifest_info.compress_type = zipfile.ZIP_DEFLATED
        manifest_info.external_attr = (0o100644 & 0xFFFF) << 16
        archive.writestr(manifest_info, json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
    digest = hashlib.sha256(output.read_bytes()).hexdigest()
    output.with_suffix(output.suffix + ".sha256").write_text(
        f"{digest}  {output.name}\n", encoding="ascii"
    )
    return digest, len(files) + 1


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=Path.cwd())
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--evidence-dir", type=Path)
    parser.add_argument("--head-sha", default="unknown")
    args = parser.parse_args()
    digest, count = build_package(args.root.resolve(), args.output.resolve(), args.evidence_dir, args.head_sha)
    print(f"PASS Quartus/Questa package: {count} files")
    print(f"SHA256 {digest}  {args.output.resolve()}")


if __name__ == "__main__":
    main()
