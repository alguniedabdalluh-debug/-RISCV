# حزمة إعداد Quartus ومحاكاة Questa

هذه الحزمة أُضيفت على فرع التدقيق فقط، ولا تعدّل RTL أو فرع main.

## تشغيل Questa
من جذر المستودع:
```bash
vsim -c -do quartus_simulation/sim/questa/run_all.do
```

الـscript يشغّل:
- `tb_i2c_master_mmio`
- `tb_rv32_mmio_i2c_demo_top`
- `tb_top`
- `tb_fpga_demo_top`

توجد scripts منفصلة لكل اختبار في `sim/questa/`. يجب حفظ transcript وWLF/VCD وإصدار Questa بعد التشغيل الفعلي. هذه scripts لم يتم تنفيذها هنا، فلا تُعامل كدليل نجاح Questa.

## فتح Quartus
افتح `quartus_simulation/quartus/RISCV_I2C_Demo.qpf`. المشروع محايد عن الجهاز، ويحدد top-level entity فقط ومصادر RTL. لا توجد DEVICE أو pin assignments أو I/O standards أو SDC لأن لوحة FPGA لم تُحدد بعد. لا تشغّل Fitter/TimeQuest قبل استكمال تلك الإعدادات.

## تحذيرات معروفة
- Icarus constant-select / @* sensitivity diagnostics في بعض مصفوفات CSA.
- تحذير readmemh: صورة firmware تحوي 66 كلمة بينما ROM مجالها 128 كلمة.
- واجهة الذاكرة combinational وقد تحتاج تقييمًا عند استخدام BRAM.

## الحالة المرجعية
CI #671 اجتاز 7/7 على commit `4cad0633ea20a1fdc9f2eab4bcb1e8b1174295c7`:
https://github.com/alguniedabdalluh-debug/-RISCV/actions/runs/47953609231

لا يوجد دليل حتى هذه اللقطة على Quartus Fitter أو TimeQuest أو SOF أو برمجة لوحة فعلية.
