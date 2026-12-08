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

## Evidence state

The branch's previous PR verification #694 passed 7/7 before these changes. A new PR workflow run is required for the current change set. Until that run finishes, these modifications are implemented but not yet declared verified.

The passing testbenches provide bounded digital evidence. They do not replace Questa execution, Quartus Analysis & Synthesis/Fitter/TimeQuest, board-specific pin and electrical integration, SOF generation, or a physical sensor test.

## Files changed

- `rtl/i2c_master_mmio.sv`
- `rtl/rv32_mmio_i2c_demo_top.sv`
- `tb/tb_i2c_master_mmio.sv`
- `tb/tb_i2c_default_divider.sv`
- `.github/workflows/rtl-simulation.yml`
