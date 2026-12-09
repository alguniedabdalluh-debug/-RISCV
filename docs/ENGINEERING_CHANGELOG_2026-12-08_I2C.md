> **سجل تاريخي لتغيير I²C في 8 ديسمبر 2026.** أرقام CI #700/#701 في هذا الملف تخص مراحل سابقة من PR #17. بعد ذلك أضيفت UART إلى wrapper، وأصلح framing recovery بعد فشل CI #711. أحدث RTL evidence هو CI #712 (7/7) على SHA `285795d3a08d552b491615224ece41e24faffa61`. راجع `docs/IMPLEMENTATION_STATUS.md` و`docs/PROJECT_HANDOFF_2026-12-08.md` للحالة الحالية؛ لا تخلط بين I²C changelog التاريخي والملحق UART الحالي.

# Engineering change log — I2C timing and regression hardening
Date: 2026-12-08

## Scope

This change is limited to the RISC-V32 project's I2C/MMIO path and its simulation checks. It does not touch the separate 16-bit CPU project or the 32-bit processor's ISA, decoder, CSR implementation, or Booth datapath.

## Defects addressed

### 1. Default I2C frequency rounding

The previous default-divider calculation used integer floor division:

`floor(CLK_HZ / (2 * I2C_HZ)) - 1`

When the ideal half-period was fractional, the actual clock could be faster than the requested I2C_HZ. Example: at 50 MHz with a 400 kHz target, the old calculation selected 62 half-period cycles and produced approximately 403.2 kHz.

The corrected calculation uses the ceiling of the half-period cycle count:

`ceil(CLK_HZ / (2 * I2C_HZ)) - 1`

The FSM's divider comparison makes each half-period exactly `CLKDIV + 1` system-clock cycles. For the 50 MHz / 400 kHz case, the new default is 63 cycles (divider 62), yielding approximately 396.8 kHz and never exceeding the requested nominal rate for that clock ratio. Exact ratios retain their previous values.

The register-programmed CLKDIV semantics are unchanged.

### 2. Firmware ROM initialization warning

The I2C integration ROM contains 66 generated words, while the ROM capacity is 128 words. The previous full-array `$readmemh` call emitted a non-fatal "Not enough words" warning.

The wrapper now separates:
- `IMEM_WORDS`: total ROM capacity and fetch-fault aperture.
- `IMEM_INIT_WORDS`: number of words expected in the selected firmware image.

Only the initialized image range is passed to `$readmemh`; the rest of ROM remains pre-filled with NOP. The parameter must match the chosen firmware image length and not exceed IMEM_WORDS.

## Regression additions

- Added `tb/tb_i2c_default_divider.sv` to verify 50 MHz/400 kHz, 50 MHz/100 kHz, and 1 MHz/100 kHz reset-divider values.
- Extended `tb/tb_i2c_master_mmio.sv` to hold SCL low during an active address-byte high phase, verify timeout aborts the in-flight operation and releases the master's open-drain outputs, clear sticky IRQ causes using W1C, and verify a new START/STOP succeeds after the target releases SCL.
- Added both checks to GitHub Actions and included the new divider testbench in the CI library snapshot.

## Verification evidence — completed

GitHub Actions [PR run #700](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47971177199) completed **7/7 PASS** on audit branch head `4a1315b6e971838289a1d282456fe4ad5accf5f4` as part of the PR #17 merge candidate targeting `feature/mmio-i2c-controller`.

The later documentation-only synchronization head `803fe1ef42c3f422219e9619517edf2aa17ab82f` also passed [PR CI #701 — 7/7 PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47971708245). This was a follow-up documentation/branch integrity run, not a new RTL modification.

- Icarus simulation passed all existing core regressions, the expanded I2C protocol test, the new divider regression, firmware regeneration, and CPU/MMIO/I2C/sensor-BFM/IRQ/MRET integration.
- Verilator strict lint passed.
- Yosys structural checks passed with zero reported structural problems. These are generic Yosys checks, not Intel device fitting.
- Formal Booth CSA invariant passed.
- Direct DUT/Sail DII and Sail RVFI-DII reference jobs passed.
- FPGA demo simulation passed.
- The integration log no longer contains the prior short-image `$readmemh` warning.

The evidence is bounded RTL simulation/lint/generic synthesis structure. It does not replace Questa execution, Quartus Analysis & Synthesis/Fitter/TimeQuest, board-specific pin and electrical integration, SOF generation, or a physical sensor test. The code remains in a Draft PR and is not merged.

## Files changed

- `rtl/i2c_master_mmio.sv`
- `rtl/rv32_mmio_i2c_demo_top.sv`
- `tb/tb_i2c_master_mmio.sv`
- `tb/tb_i2c_default_divider.sv`
- `.github/workflows/rtl-simulation.yml`


## 2026-12-09 — verified follow-up on exact CI #800 head

The I²C START/STOP SDA-release hardening and UART IRQ_EN reserved-bit correction were both included in the tested head `98a3fa941a988ce31aee968a8a981aa656556552`. [CI #800](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48382234441) passed 7/7 jobs with 77/77 Icarus steps. The integrity guard reported 13 required files, 54 instructions and 117 validation rows with synchronized CSVs. The same run passed CPU/GCC I²C and UART ISR programs, the 14 PC protocol/client tests, and PC-control sensor-BFM end-to-end. See artifacts `16325765932` (Icarus log), `16323672747` (PC-control), `16325470773` (UART ISR), `16325440844` (I²C GCC) and `16324022336` (library snapshot).

All evidence is digital simulation/static checks. Physical connection, physical sensor, board programming and Quartus timing/fit remain unverified.
