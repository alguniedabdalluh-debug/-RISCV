# Run from the repository root:
# vsim -c -do quartus_simulation/sim/questa/run_i2c.do

onerror {puts stderr "ERROR: Questa command failed"; quit -code 1}
onElabError {puts stderr "ERROR: Questa elaboration failed"; quit -code 1}
onbreak {puts stderr "ERROR: Questa simulation was interrupted"; quit -code 1}
file mkdir build
transcript file build/questa_i2c.log
transcript on
onfinish final

foreach path [list rtl/i2c_master_mmio.sv tb/tb_i2c_master_mmio.sv] {
  if {![file exists $path]} {
    puts stderr "ERROR: Required file not found: $path"
    puts stderr "Run this script from the repository root."
    quit -code 2
  }
}
if {![file exists work]} {vlib work}
vlog -sv -work work rtl/i2c_master_mmio.sv tb/tb_i2c_master_mmio.sv
vsim -wlf build/i2c_master_mmio.wlf -voptargs=+acc work.tb_i2c_master_mmio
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
