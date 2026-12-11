# Run from repository root:
# vsim -c -do quartus_simulation/sim/questa/run_i2c_filter.do

onerror {puts stderr "ERROR: Questa I2C filter regression failed"; quit -code 1}
onElabError {puts stderr "ERROR: Questa I2C filter elaboration failed"; quit -code 1}
onbreak {puts stderr "ERROR: Questa I2C filter regression interrupted"; quit -code 1}
onfinish final
file mkdir build
transcript file build/questa_i2c_filter.log
transcript on

set work_lib build/questa_work_i2c_filter
file delete -force $work_lib
vlib $work_lib

vlog -sv -work $work_lib \
  rtl/i2c_master_mmio.sv \
  tb/tb_i2c_input_filter.sv

transcript file ""
vsim -wlf build/i2c_input_filter.wlf -voptargs=+acc $work_lib.tb_i2c_input_filter
log -r /*
transcript file build/questa_i2c_filter.log
run -all
transcript off

set fd [open build/questa_i2c_filter.log r]
set log_data [read $fd]
close $fd
if {[regexp -nocase {\$fatal|fatal:|\*\* error|\berror:|\bfail\b} $log_data]} {
  puts stderr "FAIL: I2C input filter transcript contains a fatal/error/failure marker"
  quit -code 1
}
if {![string match {*PASS I2C input filter:*} $log_data]} {
  puts stderr "FAIL: I2C input filter PASS marker not found"
  quit -code 1
}
puts "PASS Questa I2C input filter regression"
quit -f
