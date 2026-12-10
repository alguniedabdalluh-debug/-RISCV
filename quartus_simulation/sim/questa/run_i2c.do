# Run from the repository root:
# vsim -c -do quartus_simulation/sim/questa/run_i2c.do
#
# A private library prevents stale work-library modules from masking missing
# compile dependencies between this and other test processes.

onerror {puts stderr "ERROR: Questa command failed"; quit -code 1}
onElabError {puts stderr "ERROR: Questa elaboration failed"; quit -code 1}
onbreak {puts stderr "ERROR: Questa simulation was interrupted"; quit -code 1}
file mkdir build
transcript file build/questa_i2c.log
transcript on
onfinish final

set work_lib build/questa_work_i2c
file delete -force $work_lib
vlib $work_lib

foreach path [list rtl/i2c_master_mmio.sv tb/tb_i2c_master_mmio.sv] {
  if {![file exists $path]} {
    puts stderr "ERROR: Required file not found: $path"
    puts stderr "Run this script from the repository root."
    quit -code 2
  }
}
vlog -sv -work $work_lib rtl/i2c_master_mmio.sv tb/tb_i2c_master_mmio.sv
vsim -wlf build/i2c_master_mmio.wlf -voptargs=+acc $work_lib.tb_i2c_master_mmio
log -r /*
run -all

transcript file ""
set fd [open build/questa_i2c.log r]
set log_text [read $fd]
close $fd
if {[regexp -nocase {(\*\* fatal:|\*\* error:|fatal:|fail|errors:[[:space:]]*[1-9])} $log_text]} {
  puts stderr "FAIL: I2C transcript contains a fatal/error/failure marker"
  quit -code 1
}
if {![regexp -nocase {PASS I2C MMIO master:} $log_text]} {
  puts stderr "FAIL: I2C PASS marker is missing from transcript"
  quit -code 1
}
puts stdout "PASS: I2C MMIO master Questa run"
quit -f
