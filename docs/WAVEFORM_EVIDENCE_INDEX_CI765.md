# فهرس أدلة المحاكاة والموجات — CI #765

## نقطة مرجعية
- Commit: `2dc31d04d16394dd350f657a1956e92c41efcc78`
- CI run: `48347209799` — 7/7 PASS
- Icarus artifact: `16307835542`
- Artifact expiry: 2027-03-09 (حسب سجل GitHub)

## سجل الاختبارات
| المجال | المصدر/الاختبار | النتيجة المثبتة في CI #765 | الأثر |
|---|---|---|---|
| ISA guard | `scripts/check_risc_library.py` ضمن Icarus workflow | 54 ISA entries؛ 113 validation rows؛ 13 required files؛ CSV sync | project snapshot 16307655786 |
| Core/retirement | self-checking testbenches + independent RV32IM/Zicsr oracle | PASS بحسب Icarus job | iverilog log 16307835542 |
| RV32M | unit/differential + full-core stress | PASS ضمن Icarus | iverilog log 16307835542 |
| Trap/CSR | `tb/tb_trap_csr.sv`, `tb/tb_zicsr.sv` | PASS ضمن Icarus | iverilog log 16307835542 |
| FENCE | `tb/tb_fence.sv` | PASS؛ FENCE.I illegal خارج Zifencei | iverilog log 16307835542 |
| UART unit/MMIO | `tb/tb_uart_mmio.sv` | PASS protocol regression | iverilog log 16307835542 |
| I2C master | I2C protocol BFM/regression | PASS START/WRITE/RESTART/READ/NACK/STOP والسيناريوهات المدرجة | iverilog log 16307835542 |
| CPU/I2C sensor | GCC G2 + sensor behavioral BFM | PASS؛ sensor=0x5A؛ DONE IRQ/W1C/MRET؛ 24,412 retired | GCC I2C artifact 16305254686 |
| CPU/UART polling | GCC G1 / CPU UART test | PASS؛ 0xA5 TX، 0x3C RX؛ 2,334 retired | GCC artifact 16307870002 |
| UART Machine ISR | GCC G3 | PASS RX/TX_DONE/error causes؛ 7 traps؛ 17 TX bytes؛ 4,340 retired | GCC UART ISR artifact 16307905025 |
| Simultaneous IRQ | external + I2C DONE + UART RX | PASS للمصادر level/pending التي غطاها الاختبار | iverilog log 16307835542 |
| Structural | Yosys | PASS ضمن checks المحددة؛ لا يساوي Quartus Fitter | Yosys artifact 16306621351 |
| Lint | Verilator | PASS ضمن lint المحدد | CI run |
| CSA invariant | formal-csa-invariant | PASS للـ invariant المحدد فقط | CI run |
| Reference | DII + Sail RVFI-DII | PASS ضمن event/reference scope | artifacts 16305788947 / 16306327404 |
| FPGA demo | fpga-demo-system | RTL simulation PASS؛ لا board evidence | artifact 16306591383 |

## موجات VCD

المسارات التالية مذكورة في ملفات الاختبار/سجلات CI، لكن لا أفترض وجود كل ملف داخل كل artifact دون فتحه والتحقق من محتوياته:
- G3 UART ISR: `build/c_baremetal_uart_irq_gcc.vcd` (موثق في سجل G3؛ أحدث CI artifact هو 16307905025).
- موجات core fetch/decode/execute/memory وtrap/CSR وI2C/UART يجب فهرستها بأسماء VCD الفعلية من ملفات testbench والـ artifacts قبل وصف signals أو time windows.
- لا أضع أرقام دورات أو نوافذ زمنية غير ظاهرة في waveform/log.

## متطلبات إكمال الفهرس
لكل VCD مستخرج: سجّل الاسم كما هو داخل artifact، testbench، أمر compile/run، parameters، expected PASS line، commit SHA، CI run، artifact ID، والإشارات ذات الصلة. لا تعتبر artifact log نفسه waveform.
