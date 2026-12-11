# فهرس حزمة مشروع RISC-V RV32IM — CI #768

**التاريخ:** 9 ديسمبر 2026  
**الفرع:** `audit/engineering-audit-2026-12-08`  
**الرأس المختبر:** `f782fb7d3f1737bcd4a2551f41b5610437163af0`  
**Workflow:** [CI #768 — 7/7 PASS](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48357850397)  
**Run ID:** `48357850397`

## الحزمة الرئيسية
- الاسم: `project-risc-library-snapshot`
- Artifact ID: `16309523669`
- الحجم: 208,547 bytes
- SHA-256: `7e7b2ea16453ec68b3cddc0f78e7515a946b03d28d7dbfaa4bd9f60f50d9d3bb`
- انتهاء الصلاحية المسجل: 2027-03-09

## أدلة المحاكاة والبرامج
| Artifact | ID | الحجم (bytes) | SHA-256 |
|---|---:|---:|---|
| iverilog-simulation-log | 16309283835 | 2,575,086 | `a478f36af873ca4440261e2a4963ce2be0a5694a95cd7b616546b0e687d56dca` |
| rv32im-gcc-baremetal-evidence | 16310967873 | 114,117 | `c409ea5e1b43be3411f8d818205767578bb269eee97dffcb8c69da35d6685f02` |
| rv32im-gcc-baremetal-i2c-evidence | 16309268947 | 1,107,065 | `89504aac11fc2ab3fd5fc06a82bc2412826777c59bd8377f088a8f0fad9a4852` |
| rv32im-gcc-baremetal-uart-isr-evidence | 16309888468 | 267,880 | `e8e76cbdecf29608ae517d21e46f8083a09926ab46c2782f1736cfcccf3bc6cb` |
| yosys-synthesis-reports | 16312036206 | 80,373 | `050ff99f767b3c3b4a92b5ff1771b2edf60089c33f789201b6ed63b624935eeb` |
| fpga-demo-system-artifacts | 16311806719 | 13,606 | `db6fabcf897bd07f549d59df0eb716b91d1d614d0c1f495d229edd85ce1eea15` |
| sail-rvfi-dii-reference-log | 16310778132 | 3,953 | `9718dad33e94a3e64709a800e0c14be5cfa8a1acbe4e74740b7d4856697e3e76` |
| direct-dii-tandem-logs | 16309298718 | 585,769 | `23629592f4fb363013f120e7af7bd9d6c6dc428b730d03c504bc277e19e81935` |

## كيفية التنزيل
افتح صفحة [CI #768](https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/48357850397)، ثم قسم Artifacts. بعد التنزيل تحقق من SHA-256 المسجل أعلاه. قد تتطلب GitHub صلاحية الوصول للمستودع.

## النتيجة والحدود
- الوظائف السبع كلها PASS على SHA `f782fb7d3f1737bcd4a2551f41b5610437163af0`.
- GCC G1/G2/G3 build-and-run PASS على RTL.
- لقطة المشروع وVCD/logs موجودة في artifacts منفصلة.
- CI #768 لا يثبت Quartus Fit/TimeQuest أو لوحة FPGA أو حساساً مادياً أو PC-host protocol/client.
- هذه الصفحة تحل محل فهرس CI #765 بوصفها أحدث لقطة، مع الاحتفاظ بالملف السابق كسجل تاريخي.
