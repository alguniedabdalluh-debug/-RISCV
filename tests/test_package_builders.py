from __future__ import annotations
import json,tempfile,unittest,zipfile
from pathlib import Path
from scripts.archive_repository import create_archive
from scripts.build_quartus_questa_package import build_package
class PackageBuilderTests(unittest.TestCase):
 def test_utf8_archive(self):
  with tempfile.TemporaryDirectory() as t:
   r=Path(t);p=r/"مشروع RISC"/"مصفوفة.csv";p.parent.mkdir(parents=True);p.write_text("index,name\n0,ADD\n",encoding="utf-8");o=r/"s.zip";create_archive(r,o,[p.relative_to(r).as_posix()])
   with zipfile.ZipFile(o) as z:self.assertEqual(z.read("مشروع RISC/مصفوفة.csv").decode(),"index,name\n0,ADD\n")
 def test_all_sources_and_same_run_evidence(self):
  with tempfile.TemporaryDirectory() as t:
   r=Path(t)/"repo";e=Path(t)/"evidence";r.mkdir();e.mkdir()
   fs={"README.md":"# t",".gitignore":"build/","RISCV_DE10_LITE.qpf":"x","RISCV_DE10_LITE.qsf":"x","RISCV_FPGA_Demo.qpf":"x","RISCV_FPGA_Demo.qsf":"x",".github/workflows/ci.yml":"x","rtl/core.sv":"x","tb/tb.sv":"x","firmware/a.hex":"x","formal/p.sv":"x","constraints/a.sdc":"x","quartus_simulation/sim/questa/run_all.do":"x","مشروع RISC/README.md":"عربي","docs/a.md":"x","scripts/a.py":"x","tests/a.py":"x","host/a.py":"x","sim/dii/a.cpp":"x"}
   for rel,data in fs.items():p=r/rel;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(data,encoding="utf-8")
   (e/"iverilog"/"build").mkdir(parents=True);(e/"iverilog"/"build"/"trace.vcd").write_text("$end");(e/"formal").mkdir();(e/"formal"/"proof.log").write_text("PASS")
   import subprocess
   subprocess.run(["git","init","-q"],cwd=r,check=True);subprocess.run(["git","add","-A"],cwd=r,check=True)
   o=Path(t)/"p.zip";d,n=build_package(r,o,e,"a"*40);o2=Path(t)/"p2.zip";d2,_=build_package(r,o2,e,"a"*40);self.assertEqual(d,d2)
   with zipfile.ZipFile(o) as z:
    names=z.namelist()
    for x in ["rtl/core.sv","tb/tb.sv","firmware/a.hex","formal/p.sv","constraints/a.sdc","quartus_simulation/sim/questa/run_all.do","مشروع RISC/README.md","docs/a.md","scripts/a.py","tests/a.py","host/a.py","sim/dii/a.cpp","CI_EVIDENCE/iverilog/build/trace.vcd","CI_EVIDENCE/formal/proof.log","PACKAGE_MANIFEST.json"]:self.assertIn(x,names)
    m=json.loads(z.read("PACKAGE_MANIFEST.json"));self.assertEqual(m["source_head"],"a"*40);self.assertEqual(m["file_count"],len(names));self.assertEqual(m["ci_evidence_file_count"],2)
if __name__=="__main__":unittest.main()
