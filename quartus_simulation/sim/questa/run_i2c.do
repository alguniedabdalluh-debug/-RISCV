# Run from the repository root:
# vsim -c -do quartus_simulation/sim/questa/run_i2c.do

onerror {puts stderr "ERROR: Questa command failed; see build/questa_i2c.log"; quit -code 1}
onbreak {puts stderr "ERROR: Questa simulation was interrupted"; quit -code 1}
file mkdir build
transcript file build/questa_i2c.log
transcript on

foreach path [list rtl/i2c_master_mmio.sv tb/tb_i2c_master_mmio.sv] {
  if {![file exists $path]} {
    puts stderr "ERROR: Required file not found: $path"
    puts stderr "Run this script from the repository root."
    quit -code 2
  }
}
if {![file exists work]} {vlib work}
vlog -sv -work work rtl/i2c_master_mmio.sv tb/tb_i2c_master_mmio.sv
vsim -c -wlf build/i2c_master_mmio.wlf -voptargs=+acc work.tb_i2c_master_mmio
log -r /*
run -all
quit -f
