`timescale 1ns/1ps
module tb_i2c_input_filter;
  logic clk = 1'b0;
  logic reset_n = 1'b0;
  logic scl_pad = 1'b1;
  logic sda_pad = 1'b1;
  logic mmio_sel = 1'b0;
  logic mmio_we = 1'b0;
  logic [7:0] mmio_addr = 8'b0;
  logic [31:0] mmio_wdata = 32'b0;
  logic [3:0] mmio_wstrb = 4'b0;
  wire [31:0] mmio_rdata;
  wire scl_drive_low, sda_drive_low, irq;

  always #10 clk = ~clk; // 50 MHz

  i2c_master_mmio #(
    .CLK_HZ(50_000_000),
    .I2C_HZ(100_000),
    .TIMEOUT_CYCLES(1_000)
  ) dut (
    .clk(clk), .reset_n(reset_n),
    .mmio_sel(mmio_sel), .mmio_we(mmio_we),
    .mmio_addr(mmio_addr), .mmio_wdata(mmio_wdata),
    .mmio_wstrb(mmio_wstrb), .mmio_rdata(mmio_rdata),
    .scl_in(scl_pad), .sda_in(sda_pad),
    .scl_drive_low(scl_drive_low), .sda_drive_low(sda_drive_low),
    .irq(irq)
  );

  initial begin
    repeat (4) @(posedge clk);
    reset_n = 1'b1;
    repeat (8) @(posedge clk);
    if (dut.scl_filtered !== 1'b1 || dut.sda_filtered !== 1'b1)
      $fatal(1, "I2C input filters did not initialize HIGH");

    // One- and two-clock pulses are 20 ns and 40 ns at 50 MHz.
    @(negedge clk); sda_pad = 1'b0;
    @(negedge clk); sda_pad = 1'b1;
    repeat (8) @(posedge clk);
    if (dut.sda_filtered !== 1'b1)
      $fatal(1, "SDA one-cycle spike was not suppressed");

    @(negedge clk); sda_pad = 1'b0;
    repeat (2) @(negedge clk); sda_pad = 1'b1;
    repeat (8) @(posedge clk);
    if (dut.sda_filtered !== 1'b1)
      $fatal(1, "SDA two-cycle 40 ns spike was not suppressed");

    @(negedge clk); scl_pad = 1'b0;
    @(negedge clk); scl_pad = 1'b1;
    repeat (8) @(posedge clk);
    if (dut.scl_filtered !== 1'b1)
      $fatal(1, "SCL one-cycle spike was not suppressed");

    @(negedge clk); scl_pad = 1'b0;
    repeat (2) @(negedge clk); scl_pad = 1'b1;
    repeat (8) @(posedge clk);
    if (dut.scl_filtered !== 1'b1)
      $fatal(1, "SCL two-cycle 40 ns spike was not suppressed");

    // Sustained changes must pass the filter in both directions.
    @(negedge clk); sda_pad = 1'b0;
    repeat (8) @(posedge clk);
    if (dut.sda_filtered !== 1'b0)
      $fatal(1, "SDA stable LOW was rejected");
    @(negedge clk); sda_pad = 1'b1;
    repeat (8) @(posedge clk);
    if (dut.sda_filtered !== 1'b1)
      $fatal(1, "SDA stable HIGH was rejected");

    @(negedge clk); scl_pad = 1'b0;
    repeat (8) @(posedge clk);
    if (dut.scl_filtered !== 1'b0)
      $fatal(1, "SCL stable LOW was rejected");
    @(negedge clk); scl_pad = 1'b1;
    repeat (8) @(posedge clk);
    if (dut.scl_filtered !== 1'b1)
      $fatal(1, "SCL stable HIGH was rejected");

    $display("PASS I2C input filter: SDA/SCL reject 20 ns and 40 ns spikes at 50 MHz and accept stable LOW/HIGH transitions");
    $finish;
  end

  initial begin
    #10_000;
    $fatal(1, "I2C input filter regression timeout");
  end
endmodule
