# Design specification — RV32IM Quartus/Questa release package

## Objective
Produce a traceable RV32IM delivery archive tied to an exact tested source revision. Preserve Arabic UTF-8 file names. Include both Quartus projects, all RTL, testbenches, firmware, selected docs/library, verification scripts and exact-run CI evidence.

## Design decisions
1. Keep functional RTL unchanged during packaging hardening; use CI #807 at source head f8c6b1117a7f2226f78e0a3d5af4131f2695ad71 as verified digital baseline.
2. Add explicit top-level IMEM_INIT_FILE path to nested I2C Quartus QSF and check the two QPF/QSF projects separately.
3. Keep Questa's four curated smoke/integration tests separate from broad Icarus coverage; no claim that Questa ran until vlog/vsim logs and WLF are inspected.
4. Use Python zipfile with UTF-8 names and normalized ZIP metadata; write a manifest and SHA-256 sidecar.
5. Generate release package only after every CI job passes. Include Icarus logs and VCD/FST from the same workflow run, clearly labelled CI_EVIDENCE.
6. Do not guess device, pins, I/O standard, voltage or SDC. Keep both projects board-neutral until board choice.
7. Work only on audit/engineering-audit-2026-12-08. Never edit main or merge PR #17 in this task.

## Acceptance
- Instruction/library/Questa/Quartus preflights pass.
- Archive builder tests Unicode and deterministic same-input output.
- Package workflow waits for all verification jobs, downloads the current run's Icarus artifact, builds ZIP, uploads ZIP + SHA.
- Manifest's source_head matches exact PR head used in the workflow.
- Human review confirms package contains all required source trees and accurately states Questa/Quartus were not executed by GitHub Actions.
