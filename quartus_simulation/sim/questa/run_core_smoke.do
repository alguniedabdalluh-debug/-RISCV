# Run from the repository root:
# vsim -c -do quartus_simulation/sim/questa/run_core_smoke.do

onerror {puts stderr "ERROR: Questa command failed"; quit -code 1}
onElabError {puts stderr "ERROR: Questa elaboration failed"; quit -code 1}
onbreak {puts stderr "ERROR: Questa simulation was interrupted"; quit -code 1}
file mkdir build
transcript file build/questa_core_smoke.log
transcript on
onfinish final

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
vsim -wlf build/core_smoke.wlf -voptargs=+acc work.tb_top
log -r /*
run -all

transcript file ""
set fd [open build/questa_core_smoke.log r]
set log_text [read $fd]
close $fd
if {[regexp -nocase {(\*\* fatal:|\*\* error:|fatal:|fail|errors:[[:space:]]*[1-9])} $log_text]} {
  puts stderr "FAIL: core smoke transcript contains a fatal/error/failure marker"
  quit -code 1
}
if {![regexp -nocase {PASS: RV32IM/Zicsr directed smoke test} $log_text]} {
  puts stderr "FAIL: core smoke PASS marker is missing from transcript"
  quit -code 1
}
puts stdout "PASS: RV32IM/Zicsr core smoke Questa run"
quit -f
