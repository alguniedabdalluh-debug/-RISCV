// Terasic DE10-Lite board-level wrapper for the RV32IM + I2C + UART system.
// Board pin polarity and Arduino header mapping are documented in
// quartus_simulation/DE10_LITE_BOARD_TARGET_AR.md.
module rv32_de10_lite_top (
  input  logic MAX10_CLK1_50,
  input  logic KEY0_N,
  input  logic SW0,
  output logic [9:0] LEDR,
  input  logic ARDUINO_IO0,   // Arduino D0 / RXD -> FPGA UART RX
  output wire  ARDUINO_IO1,   // Arduino D1 / TXD <- FPGA UART TX
  inout  wire  ARDUINO_IO14,  // Arduino SDA, open-drain
  inout  wire  ARDUINO_IO15   // Arduino SCL, open-drain
);
  wire scl_in = ARDUINO_IO15;
  wire sda_in = ARDUINO_IO14;
  wire uart_tx;
  wire scl_drive_low;
  wire sda_drive_low;
  wire [7:0] core_led;
  wire [31:0] pc_debug;
  wire [31:0] retired_count_debug;
  wire trap_debug;
  wire i2c_irq_debug;
  wire uart_irq_debug;
  wire core_irq_debug;

  // I2C is open-drain: never drive logic HIGH. External pull-ups are required.
  assign ARDUINO_IO15 = scl_drive_low ? 1'b0 : 1'bz;
  assign ARDUINO_IO14 = sda_drive_low ? 1'b0 : 1'bz;
  assign ARDUINO_IO1 = uart_tx;

  assign LEDR[7:0] = core_led;
  assign LEDR[8] = trap_debug;
  assign LEDR[9] = core_irq_debug;

  rv32_mmio_i2c_demo_top #(
    .RESET_PC(32'h80000000),
    .IMEM_WORDS(128),
    .IMEM_INIT_WORDS(66),
    .DMEM_WORDS(64),
    .CLK_HZ(50_000_000),
    .I2C_HZ(100_000),
    .I2C_TIMEOUT_CYCLES(100_000),
    .UART_BAUD_RATE(115_200),
    .IMEM_INIT_FILE("firmware/i2c_mmio_demo.hex")
  ) u_system (
    .clk(MAX10_CLK1_50),
    .reset_n(KEY0_N),
    .ext_irq(SW0),
    .scl_in(scl_in),
    .sda_in(sda_in),
    .uart_rx(ARDUINO_IO0),
    .uart_tx(uart_tx),
    .scl_drive_low(scl_drive_low),
    .sda_drive_low(sda_drive_low),
    .led(core_led),
    .pc_debug(pc_debug),
    .retired_count_debug(retired_count_debug),
    .trap_debug(trap_debug),
    .i2c_irq_debug(i2c_irq_debug),
    .uart_irq_debug(uart_irq_debug),
    .core_irq_debug(core_irq_debug)
  );
endmodule
