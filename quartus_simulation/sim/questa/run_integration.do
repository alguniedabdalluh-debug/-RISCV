transcript on
onerror {quit -code 1}
if {![file exists work]} {vlib work}
vlog -sv rtl/rv32m_booth_radix4.sv rtl/rv32im_zicsr_singlecycle_core.sv rtl/i2c_master_mmio.sv rtl/rv32_mmio_i2c_demo_top.sv tb/tb_rv32_mmio_i2c_demo_top.sv
vsim -voptargs=+acc work.tb_rv32_mmio_i2c_demo_top
add wave -r sim:/tb_rv32_mmio_i2c_demo_top/*
run -all
quit -f
