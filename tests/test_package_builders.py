from __future__ import annotations

import subprocess
import json
import tempfile
import unittest
import zipfile
from pathlib import Path

from scripts.archive_repository import create_archive
from scripts.build_quartus_questa_package import build_package


class PackageBuilderTests(unittest.TestCase):
    def test_source_archive_preserves_utf8_paths(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            source = root / "مشروع RISC" / "مصفوفة_التعليمات.csv"
            source.parent.mkdir(parents=True)
            source.write_text("index,name\n0,ADD\n", encoding="utf-8")
            output = root / "source.zip"
            create_archive(root, output, [source.relative_to(root).as_posix()])
            with zipfile.ZipFile(output) as archive:
                self.assertIn("مشروع RISC/مصفوفة_التعليمات.csv", archive.namelist())
                self.assertEqual(archive.read("مشروع RISC/مصفوفة_التعليمات.csv").decode(), "index,name\n0,ADD\n")

    def test_curated_package_includes_unicode_library_and_ci_evidence(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp) / "repo"
            evidence = Path(temp) / "evidence"
            root.mkdir()
            evidence.mkdir()
            (root / "README.md").write_text("# test", encoding="utf-8")
            (root / "RISCV_FPGA_Demo.qpf").write_text("PROJECT_REVISION = test", encoding="utf-8")
            (root / "RISCV_FPGA_Demo.qsf").write_text("set_global_assignment -name TOP_LEVEL_ENTITY test", encoding="utf-8")
            (root / "RISCV_DE10_LITE.qpf").write_text('PROJECT_REVISION = "RISCV_DE10_LITE"', encoding="utf-8")
            (root / "RISCV_DE10_LITE.qsf").write_text("set_global_assignment -name DEVICE 10M50DAF484C7G", encoding="utf-8")
            (root / ".gitignore").write_text("build/", encoding="utf-8")
            for name in [".github/workflows", "rtl", "tb", "firmware", "formal", "constraints", "quartus_simulation", "مشروع RISC"]:
                (root / name).mkdir(parents=True)
            (root / ".github/workflows" / "release.yml").write_text("name: test", encoding="utf-8")
            (root / "quartus_simulation" / "starter.txt").write_text("starter", encoding="utf-8")
            (root / "rtl" / "core.sv").write_text("module core; endmodule", encoding="utf-8")
            (root / "tb" / "tb_core.sv").write_text("module tb_core; endmodule", encoding="utf-8")
            (root / "firmware" / "demo.hex").write_text("prood", encoding="ascii")
            (root / "formal" / "proof.sv").write_text("module proof; endmodule", encoding="utf-8")
            (root / "constraints" / "DE10_LITE.sdc").write_text("create_clock -period 20.000", encoding="utf-8")
            (root / "docs").mkdir(parents=True, exist_ok=True)
            (root / "مشروع RISC" / "README.md").write_text("توثيق", encoding="utf-8")
            (root / "docs" / "DEEP_AUDIT_2026-12-11.md").write_text("تقرير التدقيق", encoding="utf-8")
            for rel in [
                "scripts/check_instruction_matrix.py", "scripts/check_risc_library.py", "scripts/check_questa_scripts.py",
                "scripts/check_quartus_project.py", "scripts/check_rv32_baremetal_image.py", "scripts/check_pc_control_image.py",
                "scripts/archive_repository.py", "scripts/build_quartus_questa_package.py",
                "scripts/make_i2c_mmio_demo.py", "scripts/make_uart_mmio_demo.py", "scripts/make_irq_concurrency_demo.py",
                "scripts/bin_to_memhex.py", "scripts/write_zero_memhex.py", "scripts/booth_reference_check.py", "scripts/retirement_reference_check.py",
                "docs/APPROVED_FORM_REQUIREMENTS_2026-12-08.md", "docs/ARCHITECTURE_AND_INTERFACE.md", "docs/ARCHITECTURE_DIAGRAMS_AR.md",
                "docs/ISA_BASELINE.md", "docs/I2C_MMIO_INTERFACE.md", "docs/UART_MMIO_INTERFACE.md", "docs/CPU_UART_INTEGRATION.md",
                "docs/PC_CONTROL_PROTOCOL_V1.md", "docs/FPGA_DEMO_SYSTEM.md", "docs/ADR-002_ASYNC_MEMORY_FPGA_FEASIBILITY.md",
                "docs/ADR-003_COMPACT_ASYNC_LOGIC_MEMORIES.md", "docs/INSTRUCTION_MATRIX_54.csv", "docs/VALIDATION_TEST_MATRIX.csv",
                "docs/IMPLEMENTATION_STATUS.md", "docs/VERIFICATION_PLAN.md", "docs/VERIFICATION_RESULTS.md",
                "docs/QUESTA_FIX_CLOSEOUT_AR_2026-12-10.md", "docs/PROJECT_PROGRESS_AND_EXECUTION_PLAN_AR_2026-12-11.md",
                "docs/DEEP_AUDIT_2026-12-11.md",
                "docs/superpowers/specs/2026-12-11-quartus-questa-package.md", "docs/superpowers/plans/2026-12-11-rv32im-package-and-validation.md",
                "host/README.md", "host/rv32pc/__init__.py", "host/rv32pc/client.py", "host/rv32pc/cli.py", "host/rv32pc/protocol.py",
                "tests/pc_control/test_client.py", "tests/pc_control/test_protocol.py",
                "tests/test_package_builders.py",
            ]:
                path = root / rel
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text("placeholder", encoding="utf-8")
            (evidence / "uart_mmio.log").write_text("PASS UART", encoding="utf-8")
            output = Path(temp) / "package.zip"
            digest, count = build_package(root, output, evidence, "testsha")
            self.assertEqual(len(digest), 64)
            self.assertGreater(count, 15)
            second_output = Path(temp) / "package-second.zip"
            second_digest, _ = build_package(root, second_output, evidence, "testsha")
            self.assertEqual(digest, second_digest, "same source inputs must produce a byte-stable package")
            with zipfile.ZipFile(output) as archive:
                names = archive.namelist()
                self.assertIn("مشروع RISC/README.md", names)
                self.assertIn("CI_EVIDENCE/uart_mmio.log", names)
                self.assertIn("PACKAGE_MANIFEST.json", names)
                self.assertIn("docs/DEEP_AUDIT_2026-12-11.md", names)
                self.assertIn("RISCV_DE10_LITE.qpf", names)
                self.assertIn("RISCV_DE10_LITE.qsf", names)
                self.assertIn("constraints/DE10_LITE.sdc", names)
                manifest = json.loads(archive.read("PACKAGE_MANIFEST.json"))
                self.assertTrue(any("DE10-Lite" in note for note in manifest["notes"]))


if __name__ == "__main__":
    unittest.main()
