transcript on
onerror {quit -code 1}
if {![file exists work]} {vlib work}
vlog -sv rtl/rv32m_booth_radix4.sv rtl/rv32im_zicsr_singlecycle_core.sv tb/rv32_retirement_trace_monitor.sv tb/tb_top.sv
vsim -voptargs=+acc work.tb_top
add wave -r sim:/tb_top/*
run -all
quit -f
