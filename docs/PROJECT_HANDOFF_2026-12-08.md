# ملخص تسليم هندسي محدث — CI #800

**التحديث الحاكم — CI #800، 9 ديسمبر 2026:** الرأس المختبر `98a3fa941a988ce31aee968a8a981aa656556552` اجتاز الوظائف السبع كلها (7/7) في [تشغيل GitHub Actions 48382234441](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48382234441). وظيفة Icarus أكملت خطواتها الـ77 دون إخفاق. فحص المكتبة تحقق من 13 ملفاً مطلوباً و54 تعليمة و117 صف تحقق، مع تطابق نسختي CSV وسلامة روابط README.

**ما تم إثباته على الرأس المختبر:**
- RV32IM/CSR/Trap/FENCE والعمليات RV32M، مع اختبار أولوية fetch-fault على MEI وجميع اختبارات الكتابة المقصودة إلى CSR.
- UART مستقل 8N1، واختبار IRQ_EN: كتابة 0xF8 إلى البتات المحجوزة ثم التأكد من قراءة صفر وعدم وجود IRQ، ثم قراءة 0x07 للبتات الثلاثة المسموحة.
- UART polling، وتزامن external/I²C/UART RX، وبرنامج C مترجم بـGNU RISC-V GCC يخدم RX وTX_DONE وأخطاء UART عبر Machine ISR.
- I²C: START/Repeated START/STOP وACK/NACK وClock Stretching والمهلة وW1C وmid-byte reset وحساب divider، مع احتجاز SDA في حالتي Repeated START وSTOP.
- GCC bare-metal: G1 arithmetic/UART، وG2 I²C sensor-BFM/DONE ISR/MRET، وG3 UART interrupt ISR.
- PC-control: 14 اختبار Python (9 FakeSerial/Client + 5 protocol)، بناء firmware بـGNU RISC-V GCC، ثم CPU/UART/I²C end-to-end مع READ_REG=0x5A وWRITE_REG=0xC3 وACK/STOP، واستعادة parser بعد إطار مبتور.
- Verilator strict lint، وYosys structural، وFormal Booth CSA invariant، وDII/Sail RVFI-DII، وFPGA demo simulation.

**حدود الإثبات:** نتائج Icarus وGCC تستخدم RTL simulation وBFMs؛ لا تثبت وصلة USB-to-UART حقيقية أو حساساً مادياً أو برمجة لوحة FPGA. لم يثبت Quartus Fitter أو TimeQuest أو SOF أو قياساً كهربائياً. لا يثبت Formal CSA صحة المعالج كاملة. PR #17 يبقى Draft/Open/Not merged وعلى base `feature/mmio-i2c-controller`.

## الأدلة والملفات الناتجة

- سجل Icarus الكامل: artifact `16325765932`.
- PC-control ELF/images/log/VCD: artifact `16323672747`.
- GCC UART ISR: artifact `16325470773`.
- GCC I²C ISR/sensor BFM: artifact `16325440844`.
- تقارير Yosys: artifact `16325320426`.
- نسخة المكتبة: artifact `16324022336`.

## متابعات ما زالت خارج نطاق الإثبات

1. إثبات الاتصال الفعلي مع PC عبر USB-to-UART لا يزال اختبار عتاد منفصلاً؛ FakeSerial وUART BFM لا يمثلان وصلة مادية.
2. الحساس المستخدم في الاختبارات نموذج سلوكي؛ لم تختبر استجابة حساس حقيقي أو الجهد أو pull-up أو rise-time.
3. لم ينفذ Quartus Fitter/TimeQuest/SOF أو اختبار لوحة. اللوحة والحساس الماديان يظلان مشروطين بتوفر العتاد.
4. خط MEIP المركب والتحقق منه يثبتان مستويات IRQ المستمرة، لا التقاط نبضات قصيرة أو event FIFO.
5. `misa=0` لا يزال اختياراً للسجل غير المنفذ؛ يجب توثيق mechanism غير معيارية لاكتشاف قدرات المنصة قبل اعتمادها في software.



---

# Engineering Handoff — RISC-V RV32IM Graduation Project
**Snapshot date:** 8 December 2026  
**Latest exact-head CI verification:** `db08937aac2aa71e05133dd114a162e7bba3ad66` (CI #749, 7/7)  
**Last RTL behavior change:** `b7553ae2921cbff50ad063b47a86a230ec1375f3` (fetch-fault-over-MEI project policy); race-free testbench correction `15e3f5ac80d77656c32b2e558b37bb8effb00e1c`  
**Branch:** `audit/engineering-audit-2026-12-08`  
**Latest CI:** #749 — 7/7 success — run ID `48014136690`  
**Preceding RTL fix CI:** #712 — 7/7 success — run ID `47983125982`  
**PR:** #17, Draft/Open/Not merged; base `feature/mmio-i2c-controller`, not `main`.

> **Current controlling update — 8 December 2026:** Current audit branch head `db08937aac2aa71e05133dd114a162e7bba3ad66` passed [GitHub Actions run #749, 7/7](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48014136690). PR #17 remains Draft/Open/Not merged and is based on `feature/mmio-i2c-controller`, not `main`. Icarus reran mandatory machine CSR behavior (including zero MISA/mconfigptr), six Zicsr operations, CSR write-intent, access-fault and FENCE regressions, RV32M/ALU stress, I²C CPU/sensor integration, CPU UART polling, and the external/I²C/UART-RX concurrent interrupt test. UART RX ISR and persistent simultaneous MEIP levels are proven; UART TX_DONE/error ISR remain open. The library guard passed 13 required files, 54 instructions, 110 validation rows, synchronized CSVs and README links.

Still open: UART TX_DONE/error ISR coverage; capture/queuing of short external interrupt pulses; ISA capability discovery for the deliberate `misa=0` behavior; PC-host interface meaning/protocol and client; a real bare-metal C application built using RISC-V GCC; final waveform/evidence catalog. The DE10-Lite FPGA prototype and physical sensor remain optional/conditional. There is no Quartus Fitter/TimeQuest/SOF/board result, actual Questa run, TestRIG vengine or ACT certification claimed.

> Use this handoff as the entry point for the next engineering session. It describes the graduation RISC-V project only. The separate 16-bit CPU with 14 instructions is an independent project; do not mix its code, ISA, tests, file paths or evidence with this RV32IM project.

## 1. Project identity and approved scope

Approved title:

**Design and Simulation of a 32-bit RISC-V RV32IM Microcontroller with Hardware Interrupts and I²C Sensor Communication**

Mandatory work derived from the registration form:
1. Synthesizable 32-bit RV32IM RTL.
2. Complete RV32I base and RV32M extension.
3. Machine-mode hardware interrupts.
4. A PC control interface (the exact interface/protocol still requires confirmation).
5. UART debugging and data transfer.
6. Testbenches and waveforms for CPU, interrupts and peripherals.
7. Bare-metal C application(s) compiled using RISC-V GCC for RV32IM.

The Intel DE10-Lite FPGA prototype and physical sensor are explicitly optional and conditional on hardware availability. The absence of an FPGA board or physical sensor is not a failure of the mandatory digital deliverable. RTL must nevertheless remain synthesizable. Yosys generic structural checks are not the same as vendor Quartus fitting.

## 2. Current repository and branch state

- Repository: https://github.com/alguniedabdalluh-debug/-RISCV
- Work branch: `audit/engineering-audit-2026-12-08`
- Current branch head: `285795d3a08d552b491615224ece41e24faffa61`
- Pull request: https://github.com/alguniedabdalluh-debug/-RISCV/pull/17
- PR #17 is Draft/Open and has not been merged. Base branch is `feature/mmio-i2c-controller`.
- Never report the branch evidence as already present on `main`. Do not merge without deliberate review.

Latest workflows:
- Latest full verification: GitHub Actions #714 — all seven jobs pass on the documentation head; source RTL is unchanged from the #712 tested head.
- RTL recovery fix: GitHub Actions #712: https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47983125982
- Run ID: `47983125982`; head SHA exactly `285795d3a08d552b491615224ece41e24faffa61`.
- Jobs all completed successfully (7/7): Yosys structural, Verilator lint, DII tandem, FPGA demo system, Icarus simulation, formal CSA invariant, Sail RVFI-DII reference.
- Icarus log messages explicitly include:
  - `PASS FENCE: global ordering point, FENCE.TSO, reserved encodings, ignored rs1/rd, no side effects, and FENCE.I illegal without Zifencei`
  - `PASS UART MMIO: 8N1 TX/RX, LSB-first, RX read-to-clear, overrun, framing error, glitch rejection, TX busy rejection, BAUD validation and IRQ/W1C`
  - `PASS RV32 MMIO/I2C integration: CPU firmware, 7-bit sensor address, register pointer, repeated START, RXDATA, peripheral IRQ, ISR W1C and MRET`
- CI #712 checked the pre-audit library snapshot: 11 required files, 54 instructions, 103 validation rows, synchronized CSV copies and valid local README links. This documentation update adds the I²C and UART interface documents to the required library inventory and adds five validation rows; the new candidate inventory is 13 required files, 54 instructions and 108 validation rows. Validation row 107 is now recorded as PASS for CI #714 on that exact documentation SHA.

## 3. ISA baseline

The source-of-truth matrix is `docs/INSTRUCTION_MATRIX_54.csv`, copied to `مشروع RISC/مصفوفة_التعليمات_54.csv`.

| Subset | Count | Instructions |
|---|---:|---|
| RV32I | 40 | ADD, SUB, SLL, SLT, SLTU, XOR, SRL, SRA, OR, AND; ADDI, SLTI, SLTIU, XORI, ORI, ANDI, SLLI, SRLI, SRAI; LB, LH, LW, LBU, LHU; SB, SH, SW; BEQ, BNE, BLT, BGE, BLTU, BGEU; JAL, JALR; LUI, AUIPC; ECALL, EBREAK, FENCE |
| RV32M | 8 | MUL, MULH, MULHSU, MULHU, DIV, DIVU, REM, REMU |
| Zicsr | 6 | CSRRW, CSRRS, CSRRC, CSRRWI, CSRRSI, CSRRCI |
| **Total** | **54** | MRET is additionally implemented/used for Machine-mode return but not counted in the 54 rows |

FENCE has been added to the RTL and a dedicated `tb/tb_fence.sv` test. The current implementation is a conservative global ordering point suitable for the present in-order, single-cycle model: no caches, store buffers, outstanding/reordered memory requests or out-of-order execution. Revisit if that architecture changes. FENCE.I is not supported because Zifencei is outside the selected scope; its unsupported encoding is tested as illegal. Do not claim RISC-V ACT certification or exhaustive proof from the 54-row count.

## 4. Current architecture files

Important paths:
- Core: `rtl/rv32im_zicsr_singlecycle_core.sv`
- Board-neutral demo top with memory/MMIO/I²C/UART: `rtl/rv32_mmio_i2c_demo_top.sv`
- I²C RTL: see source tree and `مشروع RISC/03_RTL_والتنفيذ/`
- UART RTL: `rtl/uart_mmio.sv`
- UART testbench: `tb/tb_uart_mmio.sv`
- FENCE testbench: `tb/tb_fence.sv`
- CPU/I²C system testbench: `tb/tb_rv32_mmio_i2c_demo_top.sv`
- I²C demo image: `firmware/i2c_mmio_demo.hex`
- Validation matrix: `docs/VALIDATION_TEST_MATRIX.csv` and `مشروع RISC/مصفوفة_التحقق.csv`
- ISA matrix: `docs/INSTRUCTION_MATRIX_54.csv` and `مشروع RISC/مصفوفة_التعليمات_54.csv`

Top demo defaults: RESET_PC `0x80000000`; instruction ROM capacity 128 words; initialized firmware length 66 words; data RAM 64 words; system clock 50 MHz; I²C 100 kHz; UART 115200 baud. ROM and data RAM are separate Harvard memories despite reusing the same numerical base address in their separate address spaces.

## 5. I²C subsystem — verified boundary

The system includes an I²C MMIO controller and an open-drain BFM sensor with a register map. The CPU firmware:
1. issues START;
2. sends seven-bit address `0x50` with write direction (`0xA0`);
3. writes register pointer `0x02`;
4. issues repeated START;
5. sends address with read direction (`0xA1`);
6. reads `0x5A), sends NACK, then STOP;
7. services the peripheral interrupt via Machine-mode handler, clears W1C status, and executes MRET.

The system test checks `x5 == 0x5A`, `mcause == 0x8000000B`, MIE restoration, IRQ deassertion, exactly one trap, bus inactive and SDA/SCL released high. This is a digital sensor-model test, not a physical sensor test.

I²C hardening already included ceiling division for SCL timing, active-transaction timeout/SCL-stretch recovery, correct open-drain release, and exact firmware-image length handling. Retain the older CI run history as historical evidence; latest overall checkpoint is #712.

## 6. UART subsystem — current implementation

### MMIO map
Base `0x40000100`, final register word `0x40000114`:
| Offset | Absolute address | Register | Semantics |
|---|---|---|---|
| +0x00 | 0x40000100 | DATA | write: send TX byte; read: consume RX byte and clear RX_VALID |
| +0x04 | 0x40000104 | STATUS | read-only status: TX_BUSY, TX_READY, RX_VALID, RX_OVERRUN, FRAME_ERR, TX_DONE, CONFIG_ERR, TX_OVERRUN |
| +0x08 | 0x40000108 | BAUD_DIV | system clocks per serial bit; valid minimum 8 |
| +0x0C | 0x4000010C | CTRL | bit0 TX enable, bit1 RX enable |
| +0x10 | 0x40000110 | IRQ_EN | bit0 RX, bit1 TX_DONE, bit2 error summary |
| +0x14 | 0x40000114 | IRQ_STATUS | bit0 RX_VALID is cleared by DATA read; bits1..5 are sticky W1C |

Default parameterization is 50 MHz and 115200 baud, giving a rounded divider of 434 system clocks per bit. Frame format is 8N1, LSB-first. RX passes through a two-flop synchronizer. The minimum divider is 8; BAUD_DIV is programmable while TX is idle and RX is idle. Nonzero writes to reserved upper byte lanes set CONFIG_ERR. The implementation has no FIFO, DMA, parity, hardware flow control or variable stop bits.

### Standalone regression
The self-checking UART testbench passes:
- TX and RX 8N1;
- LSB-first ordering;
- RX read-to-clear behavior;
- RX overrun retention and sticky flag;
- framing error;
- start-glitch rejection;
- TX busy write rejection and TX overrun;
- BAUD range validation;
- IRQ enable and W1C;
- minimum divider 8 and malformed-frame recovery without phantom RX_VALID.

### Top-level integration boundary
UART is instantiated in `rv32_mmio_i2c_demo_top.sv` and has top-level pins `uart_rx` / `uart_tx`, debug output `uart_irq_debug`, address decode and data mux integration. Its IRQ is ORed with I²C and external IRQ:
`core_irq = ext_irq | i2c_irq | uart_irq`.

The current top system test ties UART RX to idle high, checks TX remains idle high and that the I²C scenario does not spuriously assert UART IRQ. This verifies top-level compatibility/idle hookup, not a software-driven CPU UART read/write sequence. The CPU-to-UART MMIO and UART ISR test remains open. Simultaneous peripheral IRQ arbitration must also be tested.

## 7. UART regression failure and corrective fix (must retain history)

CI #711 on preceding head `90f1a4a715a0c99427fa6dbd1a8fcadf8dde87cd` failed:
`Minimum-divider RX mismatch: ff`.

Cause: after a malformed stop bit, RX returned straight to RX_IDLE while the serial line was still low. The tail of the same malformed frame was mistaken for a new start, resulting in a phantom byte. Latest commit `285795d3a08d552b491615224ece41e24faffa61` introduced `RX_RECOVER`; on framing error it waits until synchronized RX is high before returning to RX_IDLE. The test now verifies no phantom RX_VALID following the malformed frame. CI #712 then passed all seven jobs and the UART test; CI #714 repeated the complete suite on the current documentation head and passed 7/7.

Do not delete this failure from engineering history or report the UART as having passed on #711.

## 8. Remaining mandatory requirements

### A. CPU-to-UART software test
Create a small verified CPU firmware/test program that:
- configures CTRL, BAUD_DIV and IRQ_EN;
- transmits a byte through DATA and checks TX_BUSY/TX_DONE;
- receives a byte injected by a serial BFM and reads DATA;
- checks RX_VALID clearing and correct byte;
- enables RX/TX/error IRQs and verifies Machine-mode trap/ISR/MRET;
- proves sticky causes are cleared and no unwanted retrap occurs.
Include simultaneous I²C/UART/external IRQ scenarios.

### B. PC host control interface
Do not guess the wording in the registration form. Obtain confirmation whether it means serial PC↔microcontroller control, a PC-facing debug port, or another interface. UART is a plausible physical transport but not yet an accepted interface protocol. Once approved, define frame layout, command set, addresses/register access, error/status response, timeouts, framing/CRC policy and state machine. Then implement host-side client and host BFM with end-to-end tests. Any proposed protocol must be explicitly labelled proposal until approved.

### C. RISC-V GCC bare-metal program
Install/provision an appropriate `riscv64-unknown-elf-gcc` toolchain configured to generate RV32 code. Determine the exact ISA string (likely `-march=rv32im_zicsr` if CSR instructions are used) and `-mabi=ilp32`; do not assume this without checking compiler support and core scope. Create startup code, linker script, stack/data/BSS initialization and interrupt entry. Build at least one real C application (ideally sensor read + UART reporting), inspect disassembly, load its generated HEX/MEM into IMEM, run simulation and compare outputs. The existing 66-word hand-encoded I²C demo is not evidence of GCC C support.

### D. Waveform / evidence catalog
Index VCD files and log names; document exact compile/run commands, parameters, PASS line, expected behavior and SHA/CI run. Keep generated artifacts stable and retrievable. Avoid relying only on a generic 7/7 badge.

### E. Optional FPGA prototype
If selected and available: resolve async-read memory versus synchronous M9K feasibility, select exact device, clock and pins, establish QSF constraints, then run Quartus Analysis & Synthesis, Fitter and TimeQuest. Archive reports and SOF and perform actual board tests. This is optional per the form, not a required acceptance gate.

## 9. CI caveats and proof boundaries

- `formal-csa-invariant` checks preservation of the sum across the Booth CSA compression tree for arbitrary operands under the formal setup. It is not a proof of Booth digit recoding, all multiplier outputs, or the complete CPU.
- Sail/DII jobs compare bounded/reference traces provided by the workflow; they are not complete certification.
- Yosys structural check is generic and not Intel Quartus Fitter.
- Questa scripts are statically validated; actual `vlog/vsim` execution was not established in this checkpoint.
- FPGA-demo CI job is an RTL simulation/test target, not a physical DE10-Lite board validation.
- Icarus may print sensitivity warnings for arrays under `@*`; CI #712 nevertheless completed successfully.

## 10. Immediate continuation checklist

1. Resolve the platform/software ISA-capability discovery contract required by the deliberate `misa=0` behavior; implement and test a machine-readable descriptor only after the format is agreed.
2. Extend UART ISR coverage to TX_DONE and error causes; keep the existing RX ISR regression as the baseline.
3. Decide whether short external interrupt pulses must be captured; if required, design and verify a synchronizer/event latch or pending-bit mechanism rather than assuming the current level OR captures pulses.
4. Confirm the PC interface meaning with the supervisor; document an approved protocol before implementing the client/parser.
5. Add a RISC-V GCC RV32IM/ILP32 build pipeline, startup/linker script and run a real C bare-metal binary on the CPU model.
6. Create a stable waveform/evidence index with exact commands, parameters, PASS lines, SHA and CI artifact links.
7. Keep the FPGA prototype optional unless project acceptance changes; do not claim Quartus fit, timing, SOF or board testing without evidence.

## 11. Project separation rule

No 16-bit/14-instruction project files or results belong in this RISC-V repository. Keep the two designs, specifications, software, testbenches, matrices, waveforms and reports entirely separate.


## 12. Latest exact-head verification — CI #749

The current audit branch head `db08937aac2aa71e05133dd114a162e7bba3ad66` passed [CI #749](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48014136690) with all seven jobs successful. Icarus completed all 60 workflow steps, including library/ISA guards, CSR/Zicsr/memory/FENCE tests, arithmetic stress, I²C integration, UART polling and the simultaneous external/I²C/UART RX interrupt regression. The guard reported 13 required files, 54 instruction entries, 110 validation rows, synchronized source/library CSVs and valid README links.

The CSR regression confirms the current zero-valued `misa` and read-only `mconfigptr` behavior. It does not close the separate architectural requirement to publish a non-standard ISA capability-discovery mechanism when `misa=0`. That remains an explicit open contract.


## Authoritative update — CI #760 (9 December 2026)

The previous snapshot above is historical. The latest completed exact-code verification is [CI #760](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48340964873), 7/7 jobs PASS on `1cd884c50cadc5cd65300092da6a8c3e23f579da`. The Icarus job passed all 70 steps, including the GNU RISC-V GCC build and execution of three freestanding C programs:

- G1: 13 UART bytes, DMEM load/store, RV32M arithmetic, PASS marker; 2,334 retired instructions.
- G2: behavioral sensor value `0x5A`, START/WRITE/RESTART/READ/NACK/STOP, DONE IRQ/W1C/MRET, 15 UART bytes; 24,412 retired instructions.
- G3: UART RX/TX_DONE/FRAME/OVERRUN/CONFIG/TX_OVERRUN Machine ISR, RX read-clear, W1C, seven Machine traps and 17 UART TX bytes; 4,340 retired instructions. Artifact `rv32im-gcc-baremetal-uart-isr-evidence`, ID `16301534746`.

The same run passed simultaneous external + I²C DONE + UART RX service through the combined MEIP line, fetch-fault-over-interrupt priority, UART/I²C protocol regressions, and the integrity guard: 13 library files, 54 ISA entries, 113 validation rows, synchronized CSV copies and valid README links. CI artifacts include the library snapshot (ID `16303817324`) and full Icarus log (ID `16303887206`).

Scope remains bounded RTL simulation and the stated lint/structural/reference checks. This does not prove short external pulse capture/event FIFO, a PC host client/protocol, physical UART, physical sensor, Quartus fit/TimeQuest/SOF or board operation. FPGA board and physical sensor remain optional under the registration form. PR #17 remains Draft/Open/Not merged on base `feature/mmio-i2c-controller`.
