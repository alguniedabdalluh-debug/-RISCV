`timescale 1ns/1ps
module tb_i2c_master_mmio;
  logic clk = 1'b0;
  logic reset_n = 1'b0;
  logic mmio_sel = 1'b0;
  logic mmio_we = 1'b0;
  logic [7:0] mmio_addr = 8'b0;
  logic [31:0] mmio_wdata = 32'b0;
  logic [3:0] mmio_wstrb = 4'b0;
  logic [31:0] mmio_rdata;
  logic scl_drive_low, sda_drive_low, irq;
  logic slave_scl_drive_low = 1'b0;
  logic slave_sda_drive_low = 1'b0;
  tri1 scl;
  tri1 sda;
  integer i;
  logic [31:0] status_value;
  logic [31:0] rx_value;
  logic [7:0] captured_byte;

  assign scl = (scl_drive_low || slave_scl_drive_low) ? 1'b0 : 1'bz;
  assign sda = (sda_drive_low || slave_sda_drive_low) ? 1'b0 : 1'bz;

  always #5 clk = ~clk;

  i2c_master_mmio #(
    .CLK_HZ(1_000_000),
    .I2C_HZ(100_000),
    .TIMEOUT_CYCLES(80)
  ) dut (
    .clk(clk), .reset_n(reset_n),
    .mmio_sel(mmio_sel), .mmio_we(mmio_we),
    .mmio_addr(mmio_addr), .mmio_wdata(mmio_wdata),
    .mmio_wstrb(mmio_wstrb), .mmio_rdata(mmio_rdata),
    .scl_in(scl), .sda_in(sda),
    .scl_drive_low(scl_drive_low), .sda_drive_low(sda_drive_low),
    .irq(irq)
  );

  task automatic mmio_write(input logic [7:0] addr, input logic [31:0] data);
    begin
      @(negedge clk);
      mmio_sel = 1'b1;
      mmio_we = 1'b1;
      mmio_addr = addr;
      mmio_wdata = data;
      mmio_wstrb = 4'hf;
      @(negedge clk);
      mmio_sel = 1'b0;
      mmio_we = 1'b0;
      mmio_wstrb = 4'b0;
      mmio_addr = 8'b0;
      mmio_wdata = 32'b0;
    end
  endtask

  task automatic mmio_read(input logic [7:0] addr, output logic [31:0] data);
    begin
      @(negedge clk);
      mmio_sel = 1'b1;
      mmio_we = 1'b0;
      mmio_addr = addr;
      #1 data = mmio_rdata;
      @(negedge clk);
      mmio_sel = 1'b0;
      mmio_addr = 8'b0;
    end
  endtask

  task automatic issue_command(input logic [31:0] cmd);
    begin
      mmio_write(8'h18, cmd);
    end
  endtask

  task automatic wait_done;
    integer n;
    logic [31:0] st;
    begin
      st = 32'b0;
      for (n = 0; n < 3000; n = n + 1) begin
        mmio_read(8'h04, st);
        if (st[1] && !st[0]) n = 3000;
      end
      if (!st[1] || st[0])
        $fatal(1, "I2C timeout waiting for command completion, STATUS=%h state=%0d", st, dut.state);
    end
  endtask

  task automatic slave_ack_with_stretch;
    integer bit_index;
    begin
      captured_byte = 8'b0;
      // Sample the eight data bits, MSB first.
      for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1) begin
        @(posedge scl);
        captured_byte = {captured_byte[6:0], sda};
      end
      @(negedge scl);
      slave_sda_drive_low = 1'b1;
      // Stretch the ninth clock: the master must hold its state until SCL rises.
      slave_scl_drive_low = 1'b1;
      repeat (12) @(posedge clk);
      slave_scl_drive_low = 1'b0;
      @(posedge scl);
      @(negedge scl);
      slave_sda_drive_low = 1'b0;
    end
  endtask

  task automatic slave_ack_without_stretch;
    integer bit_index;
    begin
      captured_byte = 8'b0;
      for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1) begin
        @(posedge scl);
        captured_byte = {captured_byte[6:0], sda};
      end
      @(negedge scl);
      slave_sda_drive_low = 1'b1;
      @(posedge scl);
      @(negedge scl);
      slave_sda_drive_low = 1'b0;
    end
  endtask

  task automatic slave_send_byte(input logic [7:0] value);
    integer bit_index;
    begin
      // The master already holds SCL low between address and data phases.
      // Wait until it has accepted the READ command, then preload bit 7.
      wait (dut.state == 5'd15); // ST_READ_LOW
      slave_sda_drive_low = ~value[7];
      for (bit_index = 7; bit_index >= 0; bit_index = bit_index - 1) begin
        @(posedge scl);
        @(negedge scl);
        if (bit_index > 0)
          slave_sda_drive_low = ~value[bit_index-1];
        else
          slave_sda_drive_low = 1'b0; // Release SDA for the master's ACK.
      end
      @(posedge scl);
      if (sda !== 1'b0)
        $fatal(1, "Master did not ACK the received byte when CMD[8]=1");
      @(negedge scl);
      slave_sda_drive_low = 1'b0;
    end
  endtask

  initial begin
    $dumpfile("i2c_master_mmio.vcd");
    $dumpvars(0, tb_i2c_master_mmio);

    repeat (3) @(posedge clk);
    reset_n = 1'b1;
    repeat (3) @(posedge clk);

    // Enable the peripheral and program a short divider for simulation.
    mmio_write(8'h00, 32'h00000001);
    mmio_write(8'h10, 32'd2);
    mmio_write(8'h1C, 32'h00000007);

    // START: bus becomes active with SDA low while SCL is low.
    issue_command(32'd1);
    wait_done();
    if (scl !== 1'b0 || sda !== 1'b1)
      $fatal(1, "START must leave SCL low and SDA released after the START edge");

    // Address the sensor at 0x52 for write; the module emits 0xA4 on the wire.
    mmio_write(8'h14, 32'h00000052);
    fork
      issue_command(32'd5);
      slave_ack_without_stretch();
    join
    wait_done();
    if (captured_byte !== 8'hA4)
      $fatal(1, "TARGET write command emitted %02x instead of A4", captured_byte);

    // Send a sensor register pointer while the slave stretches the ninth clock.
    mmio_write(8'h08, 32'h0000000F);
    fork
      issue_command(32'd3);
      slave_ack_with_stretch();
    join
    wait_done();
    if (captured_byte !== 8'h0F)
      $fatal(1, "TXDATA command emitted %02x instead of 0F", captured_byte);
    mmio_read(8'h04, status_value);
    if (status_value[2] || status_value[3])
      $fatal(1, "ACK/clock-stretch write unexpectedly reported an error, STATUS=%h", status_value);

    // Repeated START must occur without an intervening STOP.
    issue_command(32'd1);
    wait_done();
    if (scl !== 1'b0 || sda !== 1'b1)
      $fatal(1, "Repeated START must leave SCL low and SDA released after the edge");

    // Address the sensor for read; the module emits 0xA5.
    fork
      issue_command(32'd6);
      slave_ack_without_stretch();
    join
    wait_done();
    if (captured_byte !== 8'hA5)
      $fatal(1, "TARGET read command emitted %02x instead of A5", captured_byte);

    // Read one byte from the sensor and ACK it.
    fork
      issue_command(32'h00000104);
      slave_send_byte(8'h5A);
    join
    wait_done();
    mmio_read(8'h0C, rx_value);
    if (rx_value[7:0] !== 8'h5A)
      $fatal(1, "Read data mismatch: expected 5A, got %h", rx_value);

    // STOP: both open-drain lines are released and rise through pull-ups.
    issue_command(32'd2);
    wait_done();
    if (scl !== 1'b1 || sda !== 1'b1)
      $fatal(1, "STOP did not release both bus lines");

    // NACK: no slave drives SDA during the ninth clock.
    issue_command(32'd1);
    wait_done();
    mmio_write(8'h08, 32'h00000055);
    issue_command(32'd3);
    wait_done();
    mmio_read(8'h04, status_value);
    if (!status_value[2])
      $fatal(1, "Missing-slave write did not set NACK status");
    issue_command(32'd2);
    wait_done();

    // Stuck-low SCL must time out and leave the controller non-busy.
    slave_scl_drive_low = 1'b1;
    issue_command(32'd1);
    wait_done();
    mmio_read(8'h04, status_value);
    if (!status_value[3] || status_value[0])
      $fatal(1, "Stuck-low SCL did not produce a clean timeout, STATUS=%h", status_value);
    slave_scl_drive_low = 1'b0;

    // IRQ is level-sensitive to enabled sticky status causes.
    if (!irq)
      $fatal(1, "Timeout interrupt was not asserted while timeout IRQ was enabled");

    $display("PASS I2C MMIO master: START, repeated START, STOP, MSB-first WRITE+ACK, READ+ACK, clock stretching, NACK and timeout");
    $finish;
  end

  initial begin
    #2_000_000;
    $fatal(1, "Global I2C testbench timeout");
  end
endmodule
