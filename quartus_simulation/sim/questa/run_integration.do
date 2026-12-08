# Run from the repository root:
# vsim -c -do quartus_simulation/sim/questa/run_integration.do

onerror {puts stderr "ERROR: Questa command failed"; quit -code 1}
onElabError {puts stderr "ERROR: Questa elaboration failed"; quit -code 1}
onbreak {puts stderr "ERROR: Questa simulation was interrupted"; quit -code 1}
file mkdir build
transcript file build/questa_integration.log
transcript on
onfinish final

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
vsim -wlf build/rv32_i2c_integration.wlf -voptargs=+acc work.tb_rv32_mmio_i2c_demo_top
log -r /*
run -all

transcript file ""
set fd [open build/questa_integration.log r]
set log_text [read $fd]
close $fd
if {[regexp -nocase {(\*\* fatal:|\*\* error:|fatal:|fail|errors:[[:space:]]*[1-9])} $log_text]} {
  puts stderr "FAIL: integration transcript contains a fatal/error/failure marker"
  quit -code 1
}
if {![regexp -nocase {PASS RV32 MMIO/I2C integration:} $log_text]} {
  puts stderr "FAIL: integration PASS marker is missing from transcript"
  quit -code 1
}
puts stdout "PASS: RV32 MMIO/I2C integration Questa run"
quit -f
