# DE10-Lite target integration — engineering note

## Target and intent

The project now includes a board-specific top-level and Quartus project for the exact Terasic DE10-Lite target, using Intel MAX 10 device **10M50DAF484C7G**. This is a reproducible board-target configuration, not a claim that the design has been synthesized, fitted, programmed, or measured on physical hardware.

## Top-level mapping

| DE10-Lite signal | FPGA pin | RTL port | Meaning |
|---|---:|---|---|
| MAX10_CLK1_50 | P11 | MAX10_CLK1_50 | 50 MHz system clock |
| KEY[0] | B8 | KEY0_N | Active-low asynchronous reset request |
| SW[0] | C10 | SW0 | External interrupt input |
| LEDR[0..7] | A8,A9,A10,B10,D13,C13,E14,D14 | LEDR[7:0] | CPU progress display |
| LEDR[8] | A11 | LEDR[8] | Trap indicator |
| LEDR[9] | B11 | LEDR[9] | Combined external/I2C/UART IRQ indicator |
| Arduino D0 / RXD | AB5 | ARDUINO_IO0 | UART RX into FPGA |
| Arduino D1 / TXD | AB6 | ARDUINO_IO1 | UART TX from FPGA |
| Arduino SDA | AB21 | ARDUINO_IO14 | I2C SDA, open-drain |
| Arduino SCL | AA20 | ARDUINO_IO15 | I2C SCL, open-drain |

Pin names and mappings follow the Terasic DE10-Lite User Manual (clock, buttons, switches, LEDs and Arduino header tables). See the board manual: https://digsys.upc.edu/csd/units/DE10_Lite/DE10-Lite_User_Manual.pdf

## Electrical and reset behavior

- KEY0 is active-low and feeds the system reset input. The system wrapper contains reset-release synchronization for the CPU/peripherals; reset assertion remains asynchronous.
- I2C pins are implemented as open-drain: the FPGA only pulls LOW or releases to high impedance. **External pull-up resistors to the correct 3.3 V I/O rail are required** unless the actual attached sensor/module explicitly provides suitable pull-ups. Never drive the I2C line HIGH push-pull.
- Arduino D0/D1 are 3.3 V FPGA I/O. Use a USB-UART adapter with compatible 3.3 V logic levels and common ground; do not connect 5 V UART logic directly.
- SW0 is routed as an external interrupt request. Keep it LOW for the supplied I2C demo firmware; that firmware is designed to service the I2C peripheral interrupt and does not demonstrate a separately wired external IRQ source.
- LEDR[7:0] expose the core's existing progress code; LEDR[8] indicates trap activity; LEDR[9] indicates combined pending IRQ.

## Quartus project and timing constraints

Open RISCV_DE10_LITE.qpf at repository root. Its QSF selects the MAX 10 device, board pins, 3.3-V LVTTL I/O standards, source list and firmware initialization. The SDC defines the 20 ns (50 MHz) clock and cuts only asynchronous input-to-first-synchronizer-stage paths.

No output-delay budget has been invented for the external UART/I2C adapter, sensor, or cabling. Review TimeQuest's unconstrained I/O paths and add interface-specific input/output delays when the attached external components and timing requirements are fixed. Do not interpret the clock constraint alone as proof of complete external I/O timing closure.

## Digital board-wrapper regression

tb/tb_de10_lite_top.sv instantiates the actual board-level wrapper, models I2C pull-ups with tri1, attaches the stateful sensor BFM, and checks:
- CPU reads sensor register 0x02 as 0x5A.
- I2C peripheral interrupt reaches Machine Mode (MEIP).
- ISR clears the peripheral interrupt and MRET restores MIE.
- SDA/SCL are released after STOP, UART TX idles HIGH, and status LEDs clear.
- Board clock/reset and physical pin wrapper are included in the same elaborated HDL hierarchy.

This regression runs in Icarus Verilog in CI. It is a digital pin-wrapper simulation, not Quartus Analysis & Synthesis, Fitter, TimeQuest sign-off, a SOF programming test, or physical board validation.

## Operator steps on the user's computer

1. Open RISCV_DE10_LITE.qpf in a compatible Quartus Prime release.
2. Confirm Quartus recognizes device 10M50DAF484C7G and all QSF pin assignments.
3. Run Analysis & Synthesis; resolve all errors and investigate every warning.
4. Run Fitter and inspect resource utilization and pin reports.
5. Run TimeQuest; review unconstrained paths and clock slack, then add external I/O delays for the actual UART/I2C devices.
6. Only after successful compilation and physical electrical review, generate the programming file and program a real board. This project does not claim that step has been performed.

## Synchronizer implementation note

The FPGA-target RTL marks the asynchronous reset-release chain, UART RX synchronizer, I2C SCL/SDA synchronizers, and core external-interrupt synchronizer with ASYNC_REG and Intel SYNCHRONIZER_IDENTIFICATION attributes. The QSF/SDC preflight checks these declarations. These attributes assist implementation tools in recognizing the chains; they do not replace CDC analysis or metastability MTBF review.

## I2C input spike qualification

The I2C master now qualifies synchronized SDA/SCL inputs over consecutive samples. At the DE10-Lite 50 MHz clock, four stable samples form an 80 ns qualification window. Any pulse shorter than 50 ns can span at most three 20 ns sampling instants, so it cannot change the qualified input. The sample count scales upward for faster system clocks. This addresses the Fast-mode/Fast-mode Plus input-filter spike requirement (tSP = 50 ns) in NXP UM10204; it does not by itself certify all I2C electrical timing or analog behavior. See https://community.nxp.com/pwmxy87654/attachments/pwmxy87654/other/18306/1/UM10204_I2CSpec.pdf?inline=true.
A dedicated Icarus and Verilator regression verifies short-pulse rejection and stable-level acceptance on both SCL and SDA.
