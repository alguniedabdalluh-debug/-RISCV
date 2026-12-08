# Run from the repository root:
# vsim -c -do quartus_simulation/sim/questa/run_core_smoke.do

onerror {puts stderr "ERROR: Questa command failed; see build/questa_core_smoke.log"; quit -code 1}
onbreak {puts stderr "ERROR: Questa simulation was interrupted"; quit -code 1}
file mkdir build
transcript file build/questa_core_smoke.log
transcript on

set required_files [list \
  rtl/rv32m_booth_radix4.sv \
  rtl/rv32im_zicsr_singlecycle_core.sv \
  tb/rv32_retirement_trace_monitor.sv \
  tb/tb_top.sv]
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
  tb/rv32_retirement_trace_monitor.sv \
  tb/tb_top.sv
vsim -c -wlf build/core_smoke.wlf -voptargs=+acc work.tb_top
log -r /*
run -all
quit -f
