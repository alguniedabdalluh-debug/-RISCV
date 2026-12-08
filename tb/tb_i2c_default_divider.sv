`timescale 1ns/1ps

module tb_i2c_default_divider;
  logic clk = 1'b0;
  logic reset_n = 1'b1;

  always #5 clk = ~clk;

  i2c_master_mmio #(
    .CLK_HZ(50_000_000),
    .I2C_HZ(400_000)
  ) dut_50m_400k (
    .clk(clk), .reset_n(reset_n),
    .mmio_sel(1'b0), .mmio_we(1'b0), .mmio_addr(8'b0),
    .mmio_wdata(32'b0), .mmio_wstrb(4'b0), .mmio_rdata(),
    .scl_in(1'b1), .sda_in(1'b1),
    .scl_drive_low(), .sda_drive_low(), .irq()
  );

  i2c_master_mmio #(
    .CLK_HZ(50_000_000),
    .I2C_HZ(100_000)
  ) dut_50m_100k (
    .clk(clk), .reset_n(reset_n),
    .mmio_sel(1'b0), .mmio_we(1'b0), .mmio_addr(8'b0),
    .mmio_wdata(32'b0), .mmio_wstrb(4'b0), .mmio_rdata(),
    .scl_in(1'b1), .sda_in(1'b1),
    .scl_drive_low(), .sda_drive_low(), .irq()
  );

  i2c_master_mmio #(
    .CLK_HZ(1_000_000),
    .I2C_HZ(100_000)
  ) dut_1m_100k (
    .clk(clk), .reset_n(reset_n),
    .mmio_sel(1'b0), .mmio_we(1'b0), .mmio_addr(8'b0),
    .mmio_wdata(32'b0), .mmio_wstrb(4'b0), .mmio_rdata(),
    .scl_in(1'b1), .sda_in(1'b1),
    .scl_drive_low(), .sda_drive_low(), .irq()
  );

  initial begin
    // Force a falling reset edge, then inspect the reset-loaded divider values.
    #1 reset_n = 1'b0;
    #1;

    // 50 MHz / (2 * 400 kHz) = 62.5 cycles. The half-period must
    // round UP to 63 cycles, giving divider 62 and <=400 kHz, not 403.2 kHz.
    if (dut_50m_400k.clkdiv_reg !== 32'd62)
      $fatal(1, "50MHz/400kHz divider expected 62, got %0d", dut_50m_400k.clkdiv_reg);

    // Exact ratios retain their previous results.
    if (dut_50m_100k.clkdiv_reg !== 32'd249)
      $fatal(1, "50MHz/100kHz divider expected 249, got %0d", dut_50m_100k.clkdiv_reg);
    if (dut_1m_100k.clkdiv_reg !== 32'd4)
      $fatal(1, "1MHz/100kHz divider expected 4, got %0d", dut_1m_100k.clkdiv_reg);

    $display("PASS I2C default divider: ceil rounding prevents target-frequency overspeed; 50MHz/400kHz=62, 50MHz/100kHz=249, 1MHz/100kHz=4");
    $finish;
  end
endmodule
