transcript on
onerror {quit -code 1}
if {![file exists work]} {vlib work}
vlog -sv rtl/rv32m_booth_radix4.sv rtl/rv32im_zicsr_singlecycle_core.sv rtl/rv32_fpga_demo_top.sv tb/tb_fpga_demo_top.sv
vsim -voptargs=+acc work.tb_fpga_demo_top
add wave -r sim:/tb_fpga_demo_top/*
run -all
quit -f
