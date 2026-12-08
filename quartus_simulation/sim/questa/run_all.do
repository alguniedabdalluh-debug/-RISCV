transcript on
onerror {quit -code 1}
if {![file exists work]} {vlib work}
vlog -sv rtl/rv32m_booth_radix4.sv rtl/rv32im_zicsr_singlecycle_core.sv rtl/i2c_master_mmio.sv rtl/rv32_fpga_demo_top.sv rtl/rv32_mmio_i2c_demo_top.sv tb/rv32_retirement_trace_monitor.sv tb/tb_top.sv tb/tb_fpga_demo_top.sv tb/tb_i2c_master_mmio.sv tb/tb_rv32_mmio_i2c_demo_top.sv

echo "=== 1/4 I2C standalone ==="
vsim -voptargs=+acc work.tb_i2c_master_mmio
run -all
quit -sim

echo "=== 2/4 CPU + I2C + sensor integration ==="
vsim -voptargs=+acc work.tb_rv32_mmio_i2c_demo_top
run -all
quit -sim

echo "=== 3/4 core smoke / retirement trace ==="
vsim -voptargs=+acc work.tb_top
run -all
quit -sim

echo "=== 4/4 compact FPGA demo ==="
vsim -voptargs=+acc work.tb_fpga_demo_top
run -all
quit -sim

echo "ALL SELECTED QUESTA TESTS FINISHED"
quit -f
