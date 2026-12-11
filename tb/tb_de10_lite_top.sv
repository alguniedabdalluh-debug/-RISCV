`timescale 1ns/1ps
module tb_de10_lite_top;
  logic MAX10_CLK1_50 = 1'b0;
  logic KEY0_N = 1'b0;
  logic SW0 = 1'b0;
  logic [9:0] LEDR;
  wire ARDUINO_IO1;
  tri1 ARDUINO_IO14;
  tri1 ARDUINO_IO15;
  wire sensor_sda_drive_low;
  logic sensor_done;
  integer trap_count = 0;

  always #10 MAX10_CLK1_50 = ~MAX10_CLK1_50;
  // Host UART is idle-high. The sensor and FPGA share true tri-state buses
  // with weak pull-ups, matching I2C open-drain electrical semantics.
  rv32_de10_lite_top dut (
    .MAX10_CLK1_50(MAX10_CLK1_50),
    .KEY0_N(KEY0_N),
    .SW0(SW0),
    .LEDR(LEDR),
    .ARDUINO_IO0(1'b1),
    .ARDUINO_IO1(ARDUINO_IO1),
    .ARDUINO_IO14(ARDUINO_IO14),
    .ARDUINO_IO15(ARDUINO_IO15)
  );

  assign ARDUINO_IO14 = sensor_sda_drive_low ? 1'b0 : 1'bz;
  i2c_sensor_register_bfm u_sensor (
    .scl(ARDUINO_IO15),
    .sda(ARDUINO_IO14),
    .sda_drive_low(sensor_sda_drive_low),
    .done(sensor_done)
  );

  always @(posedge MAX10_CLK1_50)
    if (KEY0_N && dut.u_system.trap_debug)
      trap_count = trap_count + 1;

  initial begin
    $dumpfile("build/de10_lite_board_wrapper.vcd");
    $dumpvars(0, tb_de10_lite_top);

    repeat (5) @(posedge MAX10_CLK1_50);
    #1 KEY0_N = 1'b1;

    wait(sensor_done === 1'b1);
    wait(trap_count == 1);
    repeat (12) @(posedge MAX10_CLK1_50);

    if (dut.u_system.u_core.x[5] !== 32'h0000005A)
      $fatal(1, "DE10-Lite wrapper did not return sensor value 0x5A");
    if (dut.u_system.u_core.mcause !== 32'h8000000B)
      $fatal(1, "DE10-Lite wrapper did not service the I2C MEIP interrupt");
    if (dut.u_system.u_core.mstatus[3] !== 1'b1)
      $fatal(1, "DE10-Lite wrapper MRET did not restore MIE");
    if (trap_count != 1)
      $fatal(1, "Expected exactly one interrupt trap, observed %0d", trap_count);
    if (dut.u_system.i2c_irq_debug !== 1'b0 ||
        dut.u_system.core_irq_debug !== 1'b0)
      $fatal(1, "DE10-Lite wrapper did not clear I2C/core IRQ after ISR");
    if (ARDUINO_IO14 !== 1'b1 || ARDUINO_IO15 !== 1'b1)
      $fatal(1, "DE10-Lite wrapper failed to release I2C open-drain lines");
    if (ARDUINO_IO1 !== 1'b1)
      $fatal(1, "DE10-Lite UART TX is not idle-high");
    if (LEDR[8] !== 1'b0 || LEDR[9] !== 1'b0)
      $fatal(1, "DE10-Lite status LEDs should show no active trap/IRQ after ISR");

    $display("PASS DE10-Lite board wrapper: 50MHz clock, active-low KEY0 reset, Arduino UART/I2C open-drain pins, CPU sensor read 0x5A, MEIP/ISR/W1C/MRET, LED status");
    $finish;
  end

  initial begin
    #20_000_000;
    $fatal(1, "DE10-Lite board wrapper timeout: sensor_done=%b traps=%0d",
           sensor_done, trap_count);
  end
endmodule
