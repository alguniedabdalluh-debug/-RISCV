# Run from the repository root:
# vsim -c -do quartus_simulation/sim/questa/run_all.do

onerror {puts stderr "ERROR: Questa command failed; see build/questa_run_all.log"; quit -code 1}
onbreak {puts stderr "ERROR: Questa simulation was interrupted"; quit -code 1}
file mkdir build
transcript file build/questa_run_all.log
transcript on

set required_files [list \
  rtl/rv32m_booth_radix4.sv \
  rtl/rv32im_zicsr_singlecycle_core.sv \
  rtl/i2c_master_mmio.sv \
  rtl/rv32_fpga_demo_top.sv \
  rtl/rv32_mmio_i2c_demo_top.sv \
  tb/rv32_retirement_trace_monitor.sv \
  tb/tb_top.sv \
  tb/tb_fpga_demo_top.sv \
  tb/tb_i2c_master_mmio.sv \
  tb/tb_rv32_mmio_i2c_demo_top.sv \
  firmware/demo.hex \
  firmware/i2c_mmio_demo.hex]
foreach path $required_files {
  if {![file exists $path]} {
    puts stderr "ERROR: Required file not found: $path"
    puts stderr "Run this script from the repository root."
    quit -code 2
  }
}

if {![file exists work]} {vlib work}

vlog -sv -work work \
  rtl/rv32m_booth_radix4.sv \
  rtl/rv32im_zicsr_singlecycle_core.sv \
  rtl/i2c_master_mmio.sv \
  rtl/rv32_fpga_demo_top.sv \
  rtl/rv32_mmio_i2c_demo_top.sv \
  tb/rv32_retirement_trace_monitor.sv \
  tb/tb_top.sv \
  tb/tb_fpga_demo_top.sv \
  tb/tb_i2c_master_mmio.sv \
  tb/tb_rv32_mmio_i2c_demo_top.sv

puts "=== 1/4 I2C standalone ==="
vsim -c -wlf build/i2c_standalone.wlf -voptargs=+acc work.tb_i2c_master_mmio
log -r /*
run -all
quit -sim

puts "=== 2/4 CPU + I2C + sensor integration ==="
vsim -c -wlf build/rv32_i2c_integration.wlf -voptargs=+acc work.tb_rv32_mmio_i2c_demo_top
log -r /*
run -all
quit -sim

puts "=== 3/4 core smoke / retirement trace ==="
vsim -c -wlf build/core_smoke.wlf -voptargs=+acc work.tb_top
log -r /*
run -all
quit -sim

puts "=== 4/4 compact FPGA demo ==="
vsim -c -wlf build/fpga_demo.wlf -voptargs=+acc work.tb_fpga_demo_top
log -r /*
run -all
quit -sim

puts "ALL SELECTED QUESTA TESTS FINISHED"
quit -f
