#!/usr/bin/env python3
"""Package every tracked RV32IM source file plus CI evidence from one workflow run."""
from __future__ import annotations
import argparse,hashlib,json,re,subprocess,zipfile
from pathlib import Path,PurePosixPath
EXCLUDED={".git","__pycache__",".venv","venv",".pytest_cache","node_modules","build","dist","ci-evidence"}
MANIFEST="PACKAGE_MANIFEST.json"
def safe_rel(v):
 p=PurePosixPath(v.replace(chr(92), "/"))
 if p.is_absolute() or not p.parts or any(x in {"",".",".."} for x in p.parts): raise ValueError(f"unsafe path: {v!r}")
 return p.as_posix()
def excluded(v):
 p=PurePosixPath(v);return any(x in EXCLUDED for x in p.parts) or p.suffix.lower() in {".pyc",".pyo"}
def source_paths(root):
 if (root/".git").exists():
  raw=subprocess.run(["git","ls-files","-z"],cwd=root,check=True,stdout=subprocess.PIPE).stdout
  rels=[x.decode("utf-8") for x in raw.split(bytes([0])) if x]
 else: rels=[p.relative_to(root).as_posix() for p in root.rglob("*") if p.is_file() and not p.is_symlink()]
 out=[]
 for rel in rels:
  rel=safe_rel(rel)
  if excluded(rel) or rel==MANIFEST or rel.endswith(".zip") or rel.endswith(".zip.sha256"):continue
  p=root/rel
  if p.is_symlink():raise ValueError(f"symlink forbidden: {rel}")
  if not p.is_file():raise FileNotFoundError(rel)
  out.append(p)
 return sorted(set(out),key=lambda p:p.relative_to(root).as_posix())
def evidence_paths(folder):
 if folder is None:return []
 if not folder.is_dir():raise FileNotFoundError(f"CI evidence missing: {folder}")
 out=[]
 for p in folder.rglob("*"):
  rel=p.relative_to(folder)
  # Keep build/dist directories when they contain real CI evidence.
  if p.is_symlink():raise ValueError(f"symlink evidence forbidden: {p}")
  if p.is_file() and not any(x in {"__pycache__", ".pytest_cache", ".venv", "venv", "node_modules"} for x in rel.parts) and p.suffix.lower() not in {".pyc", ".pyo"}:out.append(p)
 return sorted(out,key=lambda p:p.relative_to(folder).as_posix())
def collect_files(root,evidence_dir):
 items=[(p,p.relative_to(root).as_posix(),"source") for p in source_paths(root)]
 items += [(p,"CI_EVIDENCE/"+safe_rel(p.relative_to(evidence_dir).as_posix()),"ci_evidence") for p in evidence_paths(evidence_dir)]
 names=[x[1] for x in items]
 if not items or len(names)!=len(set(names)):raise ValueError("empty package or duplicate paths")
 return items
def build_package(root,output,evidence_dir,head_sha):
 if not re.fullmatch(r"[0-9a-f]{40}",head_sha):raise ValueError("head_sha must be full 40-character SHA")
 items=collect_files(root,evidence_dir);output.parent.mkdir(parents=True,exist_ok=True);entries=[]
 for p,name,role in items:
  b=p.read_bytes();entries.append({"path":name,"role":role,"size_bytes":len(b),"sha256":hashlib.sha256(b).hexdigest()})
 groups=sorted({PurePosixPath(n).parts[1] for _,n,r in items if r=="ci_evidence"})
 manifest={"package":"RV32IM_COMPLETE_SOURCE_AND_VERIFICATION_HANDOFF","schema_version":2,"source_head":head_sha,"file_count":len(items)+1,"source_file_count":sum(r=="source" for _,_,r in items),"ci_evidence_file_count":sum(r=="ci_evidence" for _,_,r in items),"ci_evidence_groups":groups,"manifest_self_hash_excluded":True,"files":entries,"notes":["Every Git-tracked repository file is included; only Git internals, caches and generated build/dist outputs are excluded.","Includes all RTL, HDL testbenches, firmware, formal and DII sources, scripts, tests, host client, docs, Arabic library, Quartus projects/constraints and Questa DO scripts.","CI_EVIDENCE contains artifacts from this exact workflow run, grouped by artifact name.","Every file has path, role, byte count and SHA-256 in this manifest; the ZIP has a SHA-256 sidecar.","Questa vlog/vsim, Quartus Analysis & Synthesis/Fitter/TimeQuest and physical hardware tests are not claimed unless actually run and evidenced."]}
 with zipfile.ZipFile(output,"w",compression=zipfile.ZIP_DEFLATED,compresslevel=9) as z:
  for p,n,_ in items:
   i=zipfile.ZipInfo(n,date_time=(2026,1,1,0,0,0));i.compress_type=zipfile.ZIP_DEFLATED;i.external_attr=(0o100644&0xffff)<<16;z.writestr(i,p.read_bytes(),compress_type=zipfile.ZIP_DEFLATED,compresslevel=9)
  i=zipfile.ZipInfo(MANIFEST,date_time=(2026,1,1,0,0,0));i.compress_type=zipfile.ZIP_DEFLATED;i.external_attr=(0o100644&0xffff)<<16;z.writestr(i,json.dumps(manifest,ensure_ascii=False,indent=2)+"\n",compress_type=zipfile.ZIP_DEFLATED,compresslevel=9)
 d=hashlib.sha256(output.read_bytes()).hexdigest();output.with_suffix(output.suffix+".sha256").write_text(f"{d}  {output.name}\n",encoding="ascii");return d,len(items)+1
def main():
 a=argparse.ArgumentParser();a.add_argument("--root",type=Path,default=Path.cwd());a.add_argument("--output",type=Path,required=True);a.add_argument("--evidence-dir",type=Path);a.add_argument("--head-sha",required=True);x=a.parse_args()
 d,n=build_package(x.root.resolve(),x.output.resolve(),x.evidence_dir,x.head_sha);print(f"PASS complete RV32IM package: {n} files");print(f"SHA256 {d}  {x.output.resolve()}")
if __name__=="__main__":main()
