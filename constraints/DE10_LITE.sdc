# DE10-Lite MAX10_CLK1_50 is a 50 MHz board oscillator.
create_clock -name CLOCK_50 -period 20.000 [get_ports {MAX10_CLK1_50}]
derive_clock_uncertainty

# Asynchronous external inputs are synchronized inside the RTL. Cut only the
# asynchronous input-to-first-stage paths; do not cut the synchronizer stages
# or any synchronous internal path.
set_false_path -from [get_ports {KEY0_N}]
set_false_path -from [get_ports {SW0}] -to [get_registers {*|u_system|u_core|ext_irq_meta}]
set_false_path -from [get_ports {ARDUINO_IO0}] -to [get_registers {*|u_system|u_uart|rx_meta}]
set_false_path -from [get_ports {ARDUINO_IO14}] -to [get_registers {*|u_system|u_i2c|sda_meta}]
set_false_path -from [get_ports {ARDUINO_IO15}] -to [get_registers {*|u_system|u_i2c|scl_meta}]

# No output-delay budget is invented for UART/I2C because the external adapter,
# sensor and cable timing are not specified. Review unconstrained I/O paths in
# TimeQuest and add interface-specific delays when the external hardware is fixed.
