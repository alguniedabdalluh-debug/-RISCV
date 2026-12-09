# فهرس أدلة المحاكاة والموجات — CI #768

**المرجع:** [CI #768](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48357850397)  
**Run ID:** `48357850397`  
**Commit:** `f782fb7d3f1737bcd4a2551f41b5610437163af0`  
**Artifact السجل والموجات:** `iverilog-simulation-log` — ID `16309283835`  
**SHA-256:** `a478f36af873ca4440261e2a4963ce2be0a5694a95cd7b616546b0e687d56dca`

## 1. موجات تم إثبات إنشائها في سجل CI
| VCD | Testbench / المصدر | موضوع الموجة | PASS line / الدليل |
|---|---|---|---|
| `build/trap_csr.vcd` | `tb/tb_trap_csr.sv` | synchronous traps، CSR، MRET، vectored IRQ، fetch-fault priority | PASS traps/misalignment/CSR/MRET/fetch-fault priority |
| `build/fence.vcd` | `tb/tb_fence.sv` | FENCE semantics وunsupported FENCE.I | PASS FENCE |
| `build/booth_radix4.vcd` | `tb/tb_booth_multiplier.sv` | radix-4 Booth product/partial-product datapath | PASS 401,024 signedness checks |
| `build/uart_mmio.vcd` | `tb/tb_uart_mmio.sv` | UART 8N1 TX/RX، errors، IRQ/W1C | PASS UART MMIO |
| `build/i2c_master_mmio.vcd` | `tb/tb_i2c_master_mmio.sv` | START/Repeated START/STOP، ACK/NACK، stretch/timeout | PASS I2C MMIO master |
| `build/rv32_mmio_i2c_demo.vcd` | `tb/tb_rv32_mmio_i2c_demo_top.sv` | CPU-to-I2C sensor BFM and DONE ISR | PASS RV32 MMIO/I2C integration |
| `build/cpu_uart_mmio.vcd` | `tb/tb_cpu_uart_mmio.sv` | CPU UART polling TX/RX | PASS TX=0xA5, RX=0x3C |
| `build/irq_source_concurrency.vcd` | `tb/tb_irq_source_concurrency.sv` | external + I2C DONE + UART RX concurrent pending levels | PASS simultaneous interrupt service |
| `build/c_baremetal_gcc.vcd` | `tb/tb_c_baremetal_gcc.sv` | G1 C execution, DMEM, RV32M, UART | PASS G1, retired=2334 |
| `build/c_baremetal_i2c_gcc.vcd` | `tb/tb_c_baremetal_i2c_gcc.sv` | G2 sensor transaction, DONE IRQ/W1C/MRET | PASS G2, sensor=0x5A, retired=24412 |
| `build/c_baremetal_uart_irq_gcc.vcd` | `tb/tb_c_baremetal_uart_irq_gcc.sv` | G3 UART RX/TX_DONE/error Machine ISR | PASS G3, 7 traps, retired=4340 |

The Icarus upload step explicitly includes `build/*.vcd` and `build/*.fst`; these VCDs are in artifact `16309283835`. G1/G2/G3 also have dedicated evidence artifacts containing their respective ELF/MAP/disassembly/images/log/VCD.

## 2. Reproduction commands
الأوامر الأساسية كما وردت في workflow:
- Trap/CSR compile: `iverilog -g2012 -Wall -s tb_trap_csr -o build/trap_sim rtl/rv32m_booth_radix4.sv rtl/rv32im_zicsr_singlecycle_core.sv tb/rv32_retirement_trace_monitor.sv tb/tb_trap_csr.sv`
- Trap/CSR run: `vvp build/trap_sim | tee build/trap_csr.log`
- UART compile: `iverilog -g2012 -Wall -s tb_uart_mmio -o build/uart_mmio_sim rtl/uart_mmio.sv tb/tb_uart_mmio.sv`
- I2C compile: `iverilog -g2012 -Wall -s tb_i2c_master_mmio -o build/i2c_mmio_sim rtl/i2c_master_mmio.sv tb/tb_i2c_master_mmio.sv`
- Full command sequence and all remaining test commands are maintained in `.github/workflows/rtl-simulation.yml`.

## 3. حدود تحليل الموجات
هذا الفهرس يثبت اسم VCD ومصدره وموضوع الاختبار من سجل CI. لم يتم بعد استخراج signal names وtime windows من كل ملف VCD؛ لا تُسجل قيم زمنية أو استنتاجات waveform تفصيلية قبل فتح الموجة نفسها باستخدام GTKWave أو parser والتحقق من الإشارات. سجل CI يثبت إنشاء الملفات ورفعها، وليس مراجعة بصرية لكل موجة.

## 4. نتائج إضافية مرتبطة بالأدلة
- Trap/CSR: retirement monitor سجل 264 events (239 retired, 25 traps).
- Booth: 401,024 signedness comparisons.
- Decoder: 10,000 deterministic random instruction decodes.
- GCC G1/G2/G3: 2,334 / 24,412 / 4,340 retired على الترتيب.
- تزامن IRQ يثبت level/pending scenarios فقط؛ لا يثبت التقاط نبضة external قصيرة.
- I2C sensor هو behavioral BFM، وليس حساساً مادياً.
- CI #768 لا يثبت Quartus أو FPGA board programming.


## 5. فحص محتويات VCD بعد تنزيل artifact CI #768
تم تنزيل artifact `iverilog-simulation-log` رقم `16309283835` وفحص ZIP فعلياً. احتوى على **13 ملف VCD** وملف FST واحد. جميع ملفات VCD تحمل `$timescale 1ps`. الأرقام التالية مأخوذة من رؤوس الملفات وآخر timestamp، وليست تقديرات:

| الملف | متغيرات VCD | آخر timestamp (ps) | آخر زمن (µs) |
|---|---:|---:|---:|
| `core_smoke.vcd` | 123 | 456,000 | 0.456 |
| `trap_csr.vcd` | 123 | 2,866,000 | 2.866 |
| `fence.vcd` | 91 | 426,000 | 0.426 |
| `booth_radix4.vcd` | 26 | 1,024,000 | 1.024 |
| `booth_roundtrip.vcd` | 26 | 1,024,000 | 1.024 |
| `uart_mmio.vcd` | 55 | 22,940,000 | 22.940 |
| `i2c_master_mmio.vcd` | 69 | 33,040,000 | 33.040 |
| `rv32_mmio_i2c_demo.vcd` | 246 | 433,210,000 | 433.210 |
| `cpu_uart_mmio.vcd` | 238 | 3,565,000 | 3.565 |
| `irq_source_concurrency.vcd` | 249 | 49,791,000 | 49.791 |
| `c_baremetal_gcc.vcd` | 242 | 23,405,000 | 23.405 |
| `c_baremetal_i2c_gcc.vcd` | 253 | 488,390,000 | 488.390 |
| `c_baremetal_uart_irq_gcc.vcd` | 242 | 87,070,000 | 87.070 |

أسماء إشارات top-level التي ظهرت في الرؤوس:
- Core/trap: `clk`, `reset_n`, `pc_debug`, `imem_addr`, `imem_rdata`, `dmem_addr`, `dmem_rdata`, `dmem_wdata`, `dmem_wstrb`, `trap_taken`, `ext_irq`, `imem_access_fault`, `dmem_access_fault`, `retire_count_debug`.
- UART: `uart_tx`, `uart_rx`, `uart_irq_debug`, `mmio_addr`, `mmio_wdata`, `mmio_rdata`, `mmio_wstrb`, `irq`.
- I2C: `scl`, `sda`, `scl_drive_low`, `sda_drive_low`, `sensor_done`, `sensor_sda_drive_low`, `i2c_irq_debug`.
- IRQ integration: `core_irq_debug`, `ext_irq`, `i2c_irq_debug`, `uart_irq_debug`, `trap_debug`, `pc_debug`, `retired_count_debug`.
- GCC integration: `PASS_MAGIC`, `retired_count_debug`, `pc_debug`, `uart_tx`, `trap_debug` إضافة إلى إشارات I2C في G2.

تم التحقق أيضاً من وجود `build/trap_csr.vcd` داخل ZIP، وليس فقط من رسالة dumpfile في log. موجة trap_csr تسجل 123 متغيراً حتى 2.866 µs، ويتضمن الاختبار 264 retirement-monitor events (239 retired و25 traps). لم يتم بعد توثيق جميع الإشارات الداخلية المتداخلة أو رسم time-window لكل حدث؛ ذلك يتطلب تحليل موجة موجة عند الحاجة.
