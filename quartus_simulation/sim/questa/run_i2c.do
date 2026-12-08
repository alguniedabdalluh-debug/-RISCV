transcript on
onerror {quit -code 1}
if {![file exists work]} {vlib work}
vlog -sv rtl/i2c_master_mmio.sv tb/tb_i2c_master_mmio.sv
vsim -voptargs=+acc work.tb_i2c_master_mmio
add wave -r sim:/tb_i2c_master_mmio/*
run -all
quit -f
