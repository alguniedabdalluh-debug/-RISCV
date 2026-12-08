# RISC-V Graduation Project

## Current ISA scope correction — FENCE candidate (pending CI)

The previous development matrix omitted RV32I FENCE. This candidate adds FENCE and a dedicated regression. The intended matrix is 54 rows: 40 RV32I (including FENCE), eight RV32M and six Zicsr; MRET remains additional. FENCE.I remains outside scope because Zifencei is not included. The base FENCE is conservative/global for this in-order single-cycle design. The candidate must pass the new exact-head CI before acceptance.

- Source matrix: `docs/INSTRUCTION_MATRIX_54.csv`
- Testbench: `tb/tb_fence.sv`
- RISC-V RV32I/FENCE reference: https://docs.riscv.org/reference/isa/v20260120/unpriv/rv32.html


> **المرجع الحاكم:** استمارة مشروع التخرج الرسمية 2026/2027. النموذج على لوحة FPGA DE10-Lite والحساس المادي اختياريان صراحةً، وليسا شرطاً لقبول المخرجات الأساسية.

## متطلبات المشروع الرسمية — خلاصة الحالة

| المتطلب | التصنيف | الحالة الحالية |
|---|---|---|
| RV32IM 32-bit RTL قابل للتوليف | أساسي | نواة RTL وفحوص Yosys/Verilator موجودة؛ يجب إكمال فجوة FENCE قبل ادعاء RV32I كامل |
| Machine-mode hardware interrupts | أساسي | مسار المقاطعة/CSR/MRET وتكامل I²C IRQ مختبر رقمياً |
| I²C sensor communication | أساسي | تكامل MMIO/I²C مع Sensor BFM واختبارات وموجات VCD |
| PC control interface | أساسي | غير مثبت؛ يلزم تحديد المقصود والبروتوكول |
| UART debug/data | أساسي | لا توجد وحدة UART مثبتة في المصدر المفحوص |
| Testbenches + waveforms | أساسي | توجد اختبارات ومحاكاة وVCD وCI |
| Bare-metal C عبر RISC-V GCC | أساسي | لم يثبت بعد؛ صورة 66 تعليمة الحالية ليست ناتج GCC لبرنامج C |
| DE10-Lite + حساس مادي | **اختياري** | تجربة مستقبلية عند توفر العتاد فقط |

التفاصيل والأدلة وخطة الإغلاق في [مصفوفة متطلبات الاستمارة الرسمية](docs/APPROVED_FORM_REQUIREMENTS_2026-12-08.md).

## Latest PR verification — 2026-12-08 — PASS 7/7

GitHub Actions [run #700]( https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47971177199 ) completed **7/7 PASS** for PR #17 on the exact audit-branch head `4a1315b6e971838289a1d282456fe4ad5accf5f4`. The run used GitHub's pull-request merge candidate with base `feature/mmio-i2c-controller`; it did not merge the change into `main`.


Documentation synchronization was subsequently verified on current branch head `803fe1ef42c3f422219e9619517edf2aa17ab82f` by PR run [CI #701 — 7/7 PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47971708245). This later run covers the same RTL candidate with the synchronized README/status/handoff/library documentation; CI #700 above is the exact RTL-hardening validation run.

The successful jobs were Icarus simulation, strict Verilator lint, Yosys structural checks, FPGA demo simulation, Formal Booth CSA invariant, direct DUT/Sail DII tandem, and Sail RVFI-DII replay.

New Icarus evidence in this change set:
- Standalone I2C regression passed, including a timeout during an active address-byte high phase, output release, W1C status clearing, and START/STOP recovery after SCL release.
- Default-divider regression passed: 50 MHz/400 kHz = divider 62; 50 MHz/100 kHz = 249; 1 MHz/100 kHz = 4.
- CPU/MMIO/I2C/sensor-BFM integration passed, including RXDATA, peripheral IRQ, ISR W1C and MRET.
- Firmware image remains 66 words in a 128-word ROM; `IMEM_INIT_WORDS` limits $readmemh to the initialized image range, and the previous short-image warning no longer appears in the integration transcript.

The RTL hardening is in the Draft PR branch only. No claim is made that it has been merged into `feature/mmio-i2c-controller` or `main`. Questa has not been run; its scripts are statically checked only. No Quartus Fitter/TimeQuest, SOF, physical FPGA or real-sensor test is claimed.

See the [I2C hardening change log](docs/ENGINEERING_CHANGELOG_2026-12-08_I2C.md), [I2C interface](docs/I2C_MMIO_INTERFACE.md), and [master handoff](docs/PROJECT_HANDOFF_2026-12-08.md).

## Latest RTL exact-head verification — 2026-12-08 — PASS 7/7

GitHub Actions [run #47941355536](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47941355536) completed **7/7 success** on exact head `7bba5171672f4875fdb07d5ea5f517ccdcbff67a` in branch `feature/mmio-i2c-controller`.

All seven jobs passed: Icarus simulation, strict Verilator lint, compact FPGA demo, Formal Booth CSA invariant, direct DUT/Sail DII tandem, Yosys structural check, and Sail RVFI-DII trace replay.

New I2C evidence on this exact head:
- standalone MMIO I2C protocol regression passed: reserved-bit masks, byte strobes, CLKDIV=0 rejection, active-bus configuration lock, START/repeated START/STOP, 7-bit W/R addresses, byte scoreboard, ACK/NACK, clock stretching, timeout, IRQ W1C, BUSY-write rejection, 16 deterministic pseudo-random writes (seed `C0FFEE17`), and reset during a byte;
- generated 66-instruction firmware image matched the deterministic generator;
- end-to-end CPU/MMIO/I2C/sensor BFM test passed: x5 receives `0x5A`, machine external interrupt is serviced, ISR clears DONE with W1C, and MRET restores execution without a spurious second trap;
- VCD files for the standalone I2C test and system integration are archived under `build/`.

This is digital simulation and generic structural/lint evidence. It is **not** Quartus fitting/timing closure or physical sensor/FPGA operation. See [I2C MMIO interface and limits](docs/I2C_MMIO_INTERFACE.md) and the [master handoff](docs/PROJECT_HANDOFF_2026-12-08.md).

## Approved design target

- 32-bit single-cycle RISC-V processor in SystemVerilog.
- Selected profile: exactly 53 instructions = 39 selected RV32I (FENCE excluded), eight RV32M, and six Zicsr operations.
- MRET is an additional machine-control instruction and is not counted in the 53.
- Intel Quartus is the intended FPGA toolchain.
- FPGA board/device remain unselected.

## Official-form compliance snapshot

The current selected instruction matrix contains 39 RV32I instructions because FENCE is excluded, plus eight RV32M and six Zicsr operations; MRET is additional. This is not yet the full RV32I base required by the form. The current tracked source tree also has no verified UART implementation, PC host-control interface, or C program built with RISC-V GCC. The I²C sensor BFM integration is verified in digital simulation. See [the full acceptance matrix](docs/APPROVED_FORM_REQUIREMENTS_2026-12-08.md).

## Current RTL and optional FPGA demo

- `rtl/rv32im_zicsr_singlecycle_core.sv`: selected RV32I, RV32M, Zicsr, machine traps/interrupts, and MRET.
- `rtl/rv32m_booth_radix4.sv`: combinational radix-4 Booth multiplier for MUL/MULH/MULHSU/MULHU.
- `rtl/rv32_fpga_demo_top.sv`: compact 64 × 32-bit instruction ROM and 64 × 32-bit data RAM. Both reads remain combinational; Quartus attributes target regular logic cells.
- `firmware/demo.hex`: 18 retiring instructions and a self-loop; tests word 16, final word 63, and byte/halfword lanes.
- `tb/tb_fpga_demo_top.sv`: compact-memory integration test.
- `RISCV_FPGA_Demo.qpf/.qsf`: board-neutral Quartus starter with no guessed device/pins/clock.

The compact physical demo has 256 bytes of data RAM. The simulation-only DII endpoint and extended tests retain their independent 64-KiB memory model. See [ADR-003](docs/ADR-003_COMPACT_ASYNC_LOGIC_MEMORIES.md) and [ADR-002](docs/ADR-002_ASYNC_MEMORY_FPGA_FEASIBILITY.md). This reduces the memory footprint but does not prove that the full core fits any target FPGA.

## Latest compact-memory verification — PASS 7/7

GitHub Actions [run #47876573865](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47876573865) completed **7/7 success** on exact SHA `3a97bb1f9a8ffc3bb017487dde41c930c82a4565` (branch `feature/compact-memory-validation`). Jobs: Icarus simulation, FPGA demo system, direct DUT/Sail DII tandem, Yosys structural check, Verilator lint, Booth CSA invariant, and Sail RVFI trace replay.

Verified on this exact head:
- 53-instruction architecture guard: 39 selected RV32I + 8 RV32M + 6 Zicsr; FENCE excluded and MRET outside the count.
- Full-core ALU: 190,000 checks; full-core RV32M: 100,000 checks.
- Decoder fuzz: 10,000 random 32-bit instruction words.
- Booth: 401,024 signedness checks.
- Direct DUT/Sail tandem: 26,238 matching instruction events plus 2,058 EndOfTrace/reset-probe events.
- FPGA compact demo: Icarus compile, Verilator build/run, and Yosys structural check passed. Firmware retired 18 instructions and checked word 16, final word 63 at `0x800000FC`, byte/halfword lanes, reset, and RAM retention.
- Library guard: 11 required files, 53 instruction rows, synchronized validation matrix and library copy, and all README internal links resolve. The later I2C integration library contains 102 validation rows.

This is simulation/lint/generic-structure evidence. It is **not** Quartus Analysis & Synthesis, Fitter, TimeQuest, a device utilization/Fmax report, a generated `.sof`, or physical board programming.


## Required completion gates (from the official form)

1. Complete the full RV32I base instruction set, including FENCE, and keep RV32M operations covered.
2. Implement and verify a synthesizable UART path for debugging/data transfer.
3. Resolve and implement the required PC control interface after defining its protocol.
4. Build and run at least one bare-metal C program using the RV32IM RISC-V GCC toolchain.
5. Organize acceptance testbenches, VCD waveforms and logs against every required deliverable.

**Do not add physical FPGA programming to this mandatory list.** RTL synthesizability is mandatory; DE10-Lite fitting, TimeQuest, SOF generation, board programming and a physical sensor are part of the optional prototype only.

## Normative ISA baseline

The active reference is RISC-V Ratified Specifications Library v20260120 (RV32I 2.1, M 2.0, Zicsr 2.0, Machine ISA 1.13). The instruction matrix is the source of truth.

## Optional FPGA prototype (not a core acceptance gate)

The official graduation form marks the Intel DE10-Lite prototype and physical sensor connection as **optional and conditional on hardware availability**. The mandatory requirement is synthesizable RTL plus the required simulation and software evidence. No board selection, Quartus Fitter/TimeQuest, SOF generation, or physical programming is required to claim completion of the core academic scope.

If the team elects to produce the optional prototype, use a separately tracked plan: select an exact device, add board-level pin/clock/I/O constraints and bidirectional open-drain pads for I²C, then run Quartus Analysis & Synthesis, Fitter, TimeQuest, generate SOF and test with a physical sensor. Never describe these optional stages as completed unless their artifacts exist.

## Important limits

- FENCE is excluded; this is not full RV32I/RV32IM compliance.
- No full-core formal proof, complete Booth equivalence proof, official RISC-V ACT certification, or upstream TestRIG vengine result is claimed.
- The multiplier and divider are combinational and may dominate timing.
- No Quartus fit, Fmax, .sof, or physical board test has been completed.
