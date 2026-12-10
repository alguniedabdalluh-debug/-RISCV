# Run from the repository root:
# vsim -c -do quartus_simulation/sim/questa/run_fpga_demo.do
#
# Use an isolated clean library for this test's exact RTL dependency set.

onerror {puts stderr "ERROR: Questa command failed"; quit -code 1}
onElabError {puts stderr "ERROR: Questa elaboration failed"; quit -code 1}
onbreak {puts stderr "ERROR: Questa simulation was interrupted"; quit -code 1}
file mkdir build
transcript file build/questa_fpga_demo.log
transcript on
onfinish final

set work_lib build/questa_work_fpga_demo
file delete -force $work_lib
vlib $work_lib

set required_files [list \
  rtl/rv32m_booth_radix4.sv \
  rtl/rv32im_zicsr_singlecycle_core.sv \
  rtl/rv32_fpga_demo_top.sv \
  tb/tb_fpga_demo_top.sv \
  firmware/demo.hex]
foreach path $required_files {
  if {![file exists $path]} {
    puts stderr "ERROR: Required file not found: $path"
    puts stderr "Run this script from the repository root."
    quit -code 2
  }
}
vlog -sv -work $work_lib \
  rtl/rv32m_booth_radix4.sv \
  rtl/rv32im_zicsr_singlecycle_core.sv \
  rtl/rv32_fpga_demo_top.sv \
  tb/tb_fpga_demo_top.sv
vsim -wlf build/fpga_demo.wlf -voptargs=+acc $work_lib.tb_fpga_demo_top
log -r /*
run -all

transcript file ""
set fd [open build/questa_fpga_demo.log r]
set log_text [read $fd]
close $fd
if {[regexp -nocase {(\*\* fatal:|\*\* error:|fatal:|fail|errors:[[:space:]]*[1-9])} $log_text]} {
  puts stderr "FAIL: FPGA demo transcript contains a fatal/error/failure marker"
  quit -code 1
}
if {![regexp -nocase {PASS FPGA compact demo:} $log_text]} {
  puts stderr "FAIL: FPGA demo PASS marker is missing from transcript"
  quit -code 1
}
puts stdout "PASS: FPGA compact demo Questa run"
quit -f
