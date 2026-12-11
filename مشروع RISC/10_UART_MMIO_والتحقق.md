# واجهة UART MMIO والتحقق الهندسي
**التاريخ:** 8 ديسمبر 2026  
**RTL:** `rtl/uart_mmio.sv`  
**اختبار الوحدة:** `tb/tb_uart_mmio.sv`  
**تكامل النظام:** `rtl/rv32_mmio_i2c_demo_top.sv`  
**آخر دليل:** CI #749، 7/7 jobs، الرأس المختبَر `db08937aac2aa71e05133dd114a162e7bba3ad66`، run `48014136690`.

## 1. حدود التنفيذ المثبت

تم تنفيذ وحدة UART قابلة للتوليف، تعمل عبر MMIO، للإرسال والاستقبال الكاملين بصيغة 8N1. أُنشئت لها حالة اختبار ذاتية التحقق، وأُدرجت في top الخاص بنظام RV32 مع خطوط RX/TX وفك عناوين MMIO ومخرج مقاطعة.

لكن هناك فرق مهم:
- **المثبت:** اختبار UART المستقل، وربط الوحدة في top، واختبار CPU firmware polling end-to-end لإرسال `0xA5` واستقبال `0x3C` عبر BFM، مع DATA read-to-clear وRAM PASS marker.
- **المثبت جزئياً:** UART RX Machine-mode ISR وتزامن مستويات ext/I²C/UART في CI #747.
- **غير المثبت بعد:** TX_DONE/error ISR، وبروتوكول PC معتمد وبرنامج host client.

الوصف الصحيح: **UART منفذة؛ polling TX/RX وRX ISR وتزامن مستويات IRQ مثبتة رقمياً. تبقى TX_DONE/error ISR وPC interface مفتوحتين.**

## 2. منافذ الوحدة والنظام

في top:
- `uart_rx`: دخل تسلسلي غير متزامن، مستوى الخمول High.
- `uart_tx`: خرج تسلسلي، مستوى الخمول High.
- `uart_irq_debug`: إظهار مستوى مقاطعة UART.

عنوان UART الأساسي `0x40000100` وآخر سجل `0x40000114`. الوحدة مستضافة في نافذة العناوين من `0x40000100` إلى `0x40000114`، على كلمات متباعدة 4 بايت.

الطبقة العليا توصل قراءة UART إلى mux بيانات المعالج، وتمرر الكتابة وbyte strobes، وتضمّن UART في فك أخطاء الوصول، ثم تجمع المقاطعات:

```systemverilog
assign core_irq = ext_irq | i2c_irq | uart_irq;
```

المعالج يرى خط مقاطعة مركباً واحداً. لذلك يلزم أن يفحص ISR سجلات مصادر المقاطعة لمعرفة السبب ويمسحه. اجتاز CI #747 اختبار تزامن المصادر المستمرة ext/I²C/UART RX عبر خط MEIP المركب؛ تظل النبضات الخارجية القصيرة وevent FIFO خارج الإثبات.

## 3. خريطة السجلات

| الإزاحة | العنوان المطلق | الاسم | الوظيفة |
|---|---|---|---|
| `0x00` | `0x40000100` | DATA | الكتابة ترسل بايت TX؛ القراءة تستلم بايت RX وتمسح RX_VALID |
| `0x04` | `0x40000104` | STATUS | حالة TX/RX وأعلام الأخطاء والإكمال، للقراءة فقط |
| `0x08` | `0x40000108` | BAUD_DIV | عدد دورات ساعة النظام لكل بت، الحد الأدنى 8 |
| `0x0C` | `0x4000010C` | CTRL | البت 0 تمكين TX، البت 1 تمكين RX |
| `0x10` | `0x40000110` | IRQ_EN | البت 0 مقاطعة RX، البت 1 TX_DONE، البت 2 الأخطاء |
| `0x14` | `0x40000114` | IRQ_STATUS | البت 0 هو RX_VALID ويزال بقراءة DATA؛ البتات 1..5 أعلام W1C |

### بتات STATUS

| البت | الاسم | المعنى |
|---:|---|---|
| 0 | TX_BUSY | الإرسال ما زال نشطاً |
| 1 | TX_READY | يساوي `!TX_BUSY` |
| 2 | RX_VALID | يوجد بايت مستلم لم يقرأ بعد |
| 3 | RX_OVERRUN | وصول بايت جديد قبل استهلاك السابق |
| 4 | FRAME_ERR | خطأ في إطار الاستقبال/بت الإيقاف |
| 5 | TX_DONE | اكتمل الإرسال، علم sticky |
| 6 | CONFIG_ERR | كتابة أو إعداد غير مسموح |
| 7 | TX_OVERRUN | محاولة كتابة DATA أثناء انشغال TX |

### بتات IRQ_STATUS

| البت | السبب | طريقة المسح |
|---:|---|---|
| 0 | RX_VALID | يزول بقراءة DATA، وليس W1C |
| 1 | TX_DONE | W1C |
| 2 | RX_OVERRUN | W1C |
| 3 | FRAME_ERR | W1C |
| 4 | CONFIG_ERR | W1C |
| 5 | TX_OVERRUN | W1C |

ترتفع IRQ إذا كان السبب فعالاً والتمكين المقابل في IRQ_EN مفعلاً. RX يستخدم RX_VALID كسبب مستوى، بينما بقية الأسباب أعلام sticky.

## 4. خصائص الإرسال والاستقبال والسرعة

- صيغة الإطار: start واحد منخفض، 8 data bits، دون parity، stop واحد مرتفع.
- ترتيب البيانات: LSB first.
- TX وRX لهما حالتا FSM مستقلتان.
- دخل RX يمر عبر مزامن من مرحلتين.
- BAUD_DIV يحدد عدد دورات ساعة النظام لكل بت؛ المجال المقبول 8 إلى 65535.
- لا يسمح بتعديل BAUD_DIV أثناء نشاط TX أو RX. الكتابة غير الصالحة أو أثناء القفل ترفع CONFIG_ERR.
- إعداد top الافتراضي: ساعة 50 MHz ومعدل 115200 baud، فينتج مقسّم مقرب 434 دورة/بت.
- إذا كانت قيمة divider المحسوبة من المعاملات خارج المجال، يوجد fallback إلى 434.
- لا توجد FIFO أو DMA أو parity قابلة للضبط أو RTS/CTS أو عدة stop bits.

الكتابة على البايتات العليا المحجوزة [23:16] أو [31:24] تسجل CONFIG_ERR إذا كان lane مختاراً وقيمته غير صفرية.

## 5. سلوك العمليات

### TX
1. يفعّل البرنامج CTRL[0].
2. يكتب البايت في DATA باستخدام low-byte strobe.
3. ترسل الوحدة start low ثم 8 بتات LSB-first ثم stop high.
4. يظهر TX_BUSY طوال الإطار، وTX_READY يساوي عدم انشغال المرسل.
5. عند الاكتمال يصبح TX_DONE sticky ويمكنه توليد مقاطعة.
6. إذا كتبت DATA أثناء الانشغال، ترفض الكتابة ويضبط TX_OVERRUN دون تغيير البايت الجاري إرساله.

### RX
1. يفعّل البرنامج CTRL[1].
2. تتم مزامنة الإشارة وفحص إطار 8N1.
3. عند صحة الإطار يحفظ البايت وتصبح RX_VALID=1.
4. قراءة DATA تعيد البايت وتمسح RX_VALID.
5. إذا وصل بايت ثانٍ قبل قراءة الأول، يثبت RX_OVERRUN ويحافظ على البايت السابق غير المقروء.
6. إذا كان stop bit منخفضاً يثبت FRAME_ERR، ثم يدخل المستقبل الحالة RX_RECOVER التي تنتظر عودة RX المتزامن إلى High قبل تمكين كشف start جديد. هذا يمنع احتساب بقية الإطار الفاسد كبايت جديد.

## 6. ما اجتاز الاختبار

رسالة PASS في سجل Icarus لـCI #719 تؤكد اختبار الوحدة، كما تؤكد CI #719 اختبار CPU polling TX/RX؛ وتؤكد CI #712 وما بعدها استمرار اختبارات التعافي. وتشمل أدلة الوحدة:
- إرسال واستقبال 8N1.
- ترتيب البتات LSB-first.
- مسح RX_VALID بقراءة DATA.
- overrun مع الحفاظ على البايت السابق.
- كشف framing error.
- رفض نبضة start قصيرة.
- رفض الكتابة أثناء TX busy ورفع TX_OVERRUN.
- التحقق من صلاحية BAUD_DIV.
- IRQ وW1C.
- divider الأدنى 8.
- التعافي من الإطار الفاسد دون RX_VALID وهمي.

رسالة السجل:

`PASS UART MMIO: 8N1 TX/RX, LSB-first, RX read-to-clear, overrun, framing error, glitch rejection, TX busy rejection, BAUD validation and IRQ/W1C`

اجتازت وظائف CI السبع على الرأس المحدد: Yosys structural check، Verilator lint، DII tandem reference، FPGA demo system، Icarus simulation، formal CSA invariant، Sail RVFI-DII reference.

## 7. العيب السابق وإصلاحه

فشل CI #711 على النسخة السابقة في اختبار minimum-divider RX برسالة `Minimum-divider RX mismatch: ff`. السبب أن المستقبل بعد خطأ stop bit كان يعود مباشرة إلى RX_IDLE بينما الخط ما زال منخفضاً، فتُفسر بقية الإطار الفاسد على أنها بداية إطار جديد.

أضيفت الحالة `RX_RECOVER` في commit الحالي، ولا يخرج منها المستقبل حتى يرى RX المتزامن مرتفعاً. بعد ذلك أعاد CI #712 الاختبارات واجتازها. يجب إبقاء فشل #711 في سجل التغييرات وعدم إخفائه.

## 8. الاختبارات المطلوبة التالية — لم تجتز بعد

1. برنامج CPU يكتب CTRL وBAUD_DIV وIRQ_EN وDATA عبر MMIO الحقيقي ويراقب TX.
2. BFM يرسل بايتاً إلى UART ثم يتأكد برنامج CPU من RX_VALID والبايت وread-to-clear.
3. استقبال UART IRQ على Machine mode وخدمة ISR ثم MRET دون إعادة مقاطعة فورية.
4. اختبار TX_DONE وFRAME_ERR وoverrun IRQ من خلال مسار CSR/Trap للنواة.
5. اختبار تزامن ext_irq وI²C IRQ وUART IRQ ومسح كل مصدر من ISR.
6. تطبيق PC-client وبروتوكول host لا يبدآن قبل اعتماد معنى PC interface وتفاصيل بروتوكوله مع المشرف.

حتى اجتياز هذه الاختبارات لا توصف UART بأنها تكامل PC كامل؛ توصف بأنها طرفية مستقلة ناجحة ومربوطة في top.

## 8. CPU-driven polling integration regression

A new full-system regression has been added in `tb/tb_cpu_uart_mmio.sv`. Unlike the standalone UART test, it runs an instruction image through the production single-cycle CPU and the real top-level MMIO decoder.

The generated 26-word RV32I firmware (`scripts/make_uart_mmio_demo.py`, `firmware/uart_mmio_demo.hex`) writes BAUD_DIV and CTRL, transmits byte `0xA5`, polls TX_DONE, receives a host-BFM byte `0x3C), polls RX_VALID, reads DATA and checks read-to-clear, compares the received byte, then records the result in data RAM. The BFM samples the actual top-level TX pin and drives the RX pin with 8N1 timing.

The test also checks UART configuration, CPU registers, sticky error flags, IRQ inactivity while IRQ_EN is zero, and absence of unexpected traps. Reproduction commands and the VCD signal list are in `docs/CPU_UART_INTEGRATION.md`.

**Verified status:** CPU polling TX/RX integration PASS in CI #719 and revalidated in CI #733. This still does not cover Machine-mode UART ISR or simultaneous interrupt sources.

### CPU ↔ UART polling integration

في CI #719 وأعيد التحقق منه في CI #733 و#735، شغّل CPU برنامج RV32I الذي يهيئ BAUD_DIV=16 وCTRL=3، يرسل `0xA5`، ويستقبل `0x3C` من host BFM عبر RX، ثم يقرأ DATA ويمسح RX_VALID ويخزن PASS في RAM. سجل Icarus:

`PASS CPU UART MMIO: firmware configured BAUD/CTRL, transmitted A5, received 3C through DATA polling, verified RX read-to-clear and stored the result in RAM`

هذا الاختبار لا يفعّل IRQ_EN؛ لا يُعد دليلاً على ISR.



## 9. إعادة التحقق في CI #735

أعاد Icarus تشغيل `tb_cpu_uart_mmio.sv` ونجح على الرأس `b885156d42ad8f397b3326707949beabf37e46b0`؛ يظل حد الإثبات كما هو: CPU polling TX/RX فقط مع `IRQ_EN=0`. لم يثبت CPU UART ISR ولا التعامل مع تزامن IRQ بين UART وI²C والمصدر الخارجي. مصدر التشغيل: [CI #735](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48007225836).


## 10. تكامل UART RX ISR وتزامن المقاطعات — CI #747

أضيف الاختبار `tb/tb_irq_source_concurrency.sv` وصورة البرنامج `firmware/irq_concurrency_demo.hex` التي يولدها `scripts/make_irq_concurrency_demo.py`. يستخدم الاختبار top الإنتاجي للمعالج ووحدتي I²C وUART ونموذج الحساس المستخدم في تكامل النظام.

هيأ firmware استقبال UART فقط (`BAUD_DIV=16`، و`CTRL.RX=1`، و`IRQ_EN.RX=1`) وأبقى `mstatus.MIE=0` حتى أصبحت المقاطعة الخارجية وI²C DONE وUART RX معلقة في الوقت نفسه. أرسل Host BFM البايت `0xC9`.

عند دخول Machine ISR:
1. يمسح ISR سبب I²C DONE بكتابة W1C.
2. يقرأ UART STATUS ويتحقق من RX_VALID.
3. يقرأ UART DATA، فيمسح RX_VALID، ويخزن البايت `0xC9` والحالة في RAM.
4. ينفذ MRET ويعود إلى `mepc=0x80000108` دون إعادة دخول.

اجتاز Icarus الاختبار ضمن CI #747 بنتيجة 7/7 وظائف على SHA المختبَر `003f9a0551d2962744909190cbbfcd57fc9661d0`. سجل المحاكاة:

`PASS: simultaneous external, I2C DONE and UART RX Machine-mode interrupt service; STATUS/DATA, W1C/read-clear, MRET, no level loss or retrap`

الموجة: `build/irq_source_concurrency.vcd` ضمن artifact `iverilog-simulation-log`.

**حدود الإثبات:** هذا يغلق UART RX ISR فقط؛ لا يغلق TX_DONE أو error ISR. كما يثبت تزامن مستويات مستمرة على مدخل MEIP واحد مجمع، ولا يثبت التقاط النبضات الخارجية القصيرة أو event FIFO أو بروتوكول PC. لا يثبت برنامج C مترجم بـGCC أو اتصال UART مادي.


## 11. إعادة التحقق على الرأس الحالي — CI #749

أعاد Icarus ضمن [CI #749](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48014136690) تشغيل UART polling واختبار ISR المتزامن بنجاح على الرأس `db08937aac2aa71e05133dd114a162e7bba3ad66`. اكتملت الوظائف السبع كلها. يبقى نطاق المقاطعة مثبتاً لمسار RX فقط؛ مقاطعات TX_DONE والأخطاء لم تدخل بعد في Firmware ISR regression.


## Authoritative update — CI #760 (9 December 2026)

The previous snapshot above is historical. The latest completed exact-code verification is [CI #760](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48340964873), 7/7 jobs PASS on `1cd884c50cadc5cd65300092da6a8c3e23f579da`. The Icarus job passed all 70 steps, including the GNU RISC-V GCC build and execution of three freestanding C programs:

- G1: 13 UART bytes, DMEM load/store, RV32M arithmetic, PASS marker; 2,334 retired instructions.
- G2: behavioral sensor value `0x5A`, START/WRITE/RESTART/READ/NACK/STOP, DONE IRQ/W1C/MRET, 15 UART bytes; 24,412 retired instructions.
- G3: UART RX/TX_DONE/FRAME/OVERRUN/CONFIG/TX_OVERRUN Machine ISR, RX read-clear, W1C, seven Machine traps and 17 UART TX bytes; 4,340 retired instructions. Artifact `rv32im-gcc-baremetal-uart-isr-evidence`, ID `16301534746`.

The same run passed simultaneous external + I²C DONE + UART RX service through the combined MEIP line, fetch-fault-over-interrupt priority, UART/I²C protocol regressions, and the integrity guard: 13 library files, 54 ISA entries, 113 validation rows, synchronized CSV copies and valid README links. CI artifacts include the library snapshot (ID `16303817324`) and full Icarus log (ID `16303887206`).

Scope remains bounded RTL simulation and the stated lint/structural/reference checks. This does not prove short external pulse capture/event FIFO, a PC host client/protocol, physical UART, physical sensor, Quartus fit/TimeQuest/SOF or board operation. FPGA board and physical sensor remain optional under the registration form. PR #17 remains Draft/Open/Not merged on base `feature/mmio-i2c-controller`.


## 12. توحيد عرض IRQ_EN للبتات الفعالة فقط — 9 ديسمبر 2026

تعريف سجل IRQ_EN في خريطة السجلات يحدد ثلاثة مصادر تمكين فقط: البت 0 لـ RX_VALID، والبت 1 لـ TX_DONE، والبت 2 لمجموعة أخطاء UART. لذلك فإن البتات [7:3] محجوزة، ويجب أن تُقرأ صفراً ولا تُخزَّن عند الكتابة. كان RTL يحتفظ بستة بتات رغم أن البتات [5:3] لا تقود أي مصدر IRQ؛ جرى تضييق المسجل إلى ثلاثة بتات، وتقييد مساري القراءة والكتابة إلى [2:0].

أضيف اختبار في `tb/tb_uart_mmio.sv` يكتب `0xF8` إلى IRQ_EN ثم يتحقق من أن القراءة تساوي صفراً وأنه لا يحدث IRQ جانبي، ثم يكتب `0x07` ويتحقق من سلامة قراءة البتات الثلاثة الفعالة. هذا الاختبار بانتظار إعادة التحقق الكامل في CI على الرأس التالي؛ لا تُسجّل له نتيجة نجاح قبل اكتمال التشغيل.
