# Run from the repository root:
# vsim -c -do quartus_simulation/sim/questa/run_integration.do

onerror {puts stderr "ERROR: Questa command failed; see build/questa_integration.log"; quit -code 1}
onbreak {puts stderr "ERROR: Questa simulation was interrupted"; quit -code 1}
file mkdir build
transcript file build/questa_integration.log
transcript on

set required_files [list \
  rtl/rv32m_booth_radix4.sv \
  rtl/rv32im_zicsr_singlecycle_core.sv \
  rtl/i2c_master_mmio.sv \
  rtl/rv32_mmio_i2c_demo_top.sv \
  tb/tb_rv32_mmio_i2c_demo_top.sv \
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
  rtl/rv32_mmio_i2c_demo_top.sv \
  tb/tb_rv32_mmio_i2c_demo_top.sv
vsim -c -wlf build/rv32_i2c_integration.wlf -voptargs=+acc work.tb_rv32_mmio_i2c_demo_top
log -r /*
run -all
quit -f
