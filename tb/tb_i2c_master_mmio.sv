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
  logic [31:0] status_value;
  logic [31:0] rx_value;
  integer start_count = 0;
  integer stop_count = 0;
  integer i;

  assign scl = (scl_drive_low || slave_scl_drive_low) ? 1'b0 : 1'bz;
  assign sda = (sda_drive_low || slave_sda_drive_low) ? 1'b0 : 1'bz;

  always #5 clk = ~clk;

  // START and STOP are defined only by SDA transitions while SCL is HIGH.
  always @(negedge sda) begin
    if (scl === 1'b1) start_count = start_count + 1;
  end
  always @(posedge sda) begin
    if (scl === 1'b1) stop_count = stop_count + 1;
  end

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

  // Target receives one MSB-first byte and ACKs it. stretch_cycles=0 means
  // normal ACK; otherwise it holds SCL low during the ninth clock.
  task automatic slave_receive_and_ack(
    input logic [7:0] expected,
    input integer stretch_cycles
  );
    logic [7:0] observed;
    integer bit_index;
    begin
      observed = 8'b0;
      for (bit_index = 7; bit_index >= 0; bit_index = bit_index - 1) begin
        @(posedge scl);
        observed[bit_index] = sda;
        @(negedge scl);
      end
      if (observed !== expected)
        $fatal(1, "I2C WRITE byte mismatch: expected=%02h observed=%02h", expected, observed);

      slave_sda_drive_low = 1'b1;
      if (stretch_cycles > 0) begin
        slave_scl_drive_low = 1'b1;
        repeat (stretch_cycles) @(posedge clk);
        slave_scl_drive_low = 1'b0;
      end
      @(posedge scl);
      if (sda !== 1'b0)
        $fatal(1, "Target ACK was not present during the ninth clock");
      @(negedge scl);
      slave_sda_drive_low = 1'b0;
    end
  endtask

  // Target transmits a byte, then checks the controller's ACK/NACK response.
  task automatic slave_send_byte(
    input logic [7:0] value,
    input logic expect_ack
  );
    integer bit_index;
    begin
      slave_sda_drive_low = ~value[7];
      for (bit_index = 7; bit_index >= 0; bit_index = bit_index - 1) begin
        @(posedge scl);
        @(negedge scl);
        if (bit_index > 0)
          slave_sda_drive_low = ~value[bit_index-1];
        else
          slave_sda_drive_low = 1'b0; // Release SDA for the controller's response.
      end
      @(posedge scl);
      if (expect_ack && (sda !== 1'b0))
        $fatal(1, "Controller did not ACK the received byte");
      if (!expect_ack && (sda !== 1'b1))
        $fatal(1, "Controller did not NACK the final received byte");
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

    // Enable I2C, set short simulation timing and enable all IRQ causes.
    mmio_write(8'h00, 32'h00000001);
    mmio_write(8'h10, 32'd4);
    mmio_write(8'h14, 32'h00000050); // 7-bit target address 0x50
    mmio_write(8'h1C, 32'h0000000F);

    // A disabled controller must reject commands and raise the error IRQ.
    mmio_write(8'h00, 32'h00000000);
    issue_command(32'd1);
    wait_done();
    mmio_read(8'h04, status_value);
    if (!status_value[4] || status_value[5] || status_value[0] || !irq)
      $fatal(1, "Disabled-controller command was not rejected/IRQed, STATUS=%h", status_value);
    mmio_write(8'h20, 32'h00000012); // W1C: command error + completion
    if (irq)
      $fatal(1, "IRQ did not clear after W1C of disabled-controller error");
    mmio_write(8'h00, 32'h00000001);

    // Commands requiring an active transaction must be rejected before START.
    issue_command(32'd3);
    wait_done();
    mmio_read(8'h04, status_value);
    if (!status_value[4] || status_value[5] || status_value[0] || !irq)
      $fatal(1, "WRITE-before-START was not rejected cleanly/IRQed, STATUS=%h", status_value);
    mmio_write(8'h20, 32'h00000012); // W1C: command error + completion
    if (irq)
      $fatal(1, "IRQ did not clear after W1C of WRITE-before-START error");

    // START: SDA falls while SCL is high; the controller then holds SCL low
    // and releases SDA during the active transaction.
    issue_command(32'd1);
    wait_done();
    if (scl !== 1'b0 || sda !== 1'b1)
      $fatal(1, "START did not enter active-low SCL / released-SDA state");
    if (start_count != 1)
      $fatal(1, "Expected one START edge, observed %0d", start_count);
    mmio_read(8'h04, status_value);
    if (!status_value[5])
      $fatal(1, "BUS_ACTIVE status did not assert after START");

    // Send the programmed 7-bit address plus W bit (0x50 << 1 = 0xA0).
    // The target stretches SCL during the ACK clock.
    fork
      issue_command(32'd5);
      slave_receive_and_ack(8'hA0, 12);
    join
    wait_done();
    mmio_read(8'h04, status_value);
    if (status_value[2] || status_value[3])
      $fatal(1, "Address ACK/clock stretching reported an error, STATUS=%h", status_value);

    // Write a payload byte without STOP; the bus must remain active.
    mmio_write(8'h08, 32'h000000A5);
    fork
      issue_command(32'd3);
      slave_receive_and_ack(8'hA5, 0);
    join
    wait_done();
    if (scl !== 1'b0 || sda !== 1'b1)
      $fatal(1, "Byte completion incorrectly released the bus / generated STOP");

    // Repeated START followed by the programmed address plus R bit (0xA1).
    issue_command(32'd1);
    wait_done();
    if (start_count != 2)
      $fatal(1, "Repeated START not detected; start_count=%0d", start_count);

    fork
      issue_command(32'd6);
      slave_receive_and_ack(8'hA1, 0);
    join
    wait_done();

    // Receive one byte and ACK because another byte follows.
    fork
      issue_command(32'h00000104);
      slave_send_byte(8'h5A, 1'b1);
    join
    wait_done();
    mmio_read(8'h0C, rx_value);
    if (rx_value[7:0] !== 8'h5A)
      $fatal(1, "Read data mismatch: expected 5A, got %h", rx_value);

    // Receive the final byte and NACK it as required before STOP.
    fork
      issue_command(32'h00000004);
      slave_send_byte(8'hC3, 1'b0);
    join
    wait_done();
    mmio_read(8'h0C, rx_value);
    if (rx_value[7:0] !== 8'hC3)
      $fatal(1, "Second read data mismatch: expected C3, got %h", rx_value);

    // STOP: SDA rises while SCL is high and the controller releases the bus.
    issue_command(32'd2);
    wait_done();
    if (scl !== 1'b1 || sda !== 1'b1)
      $fatal(1, "STOP did not release both bus lines");
    mmio_read(8'h04, status_value);
    if (status_value[5])
      $fatal(1, "BUS_ACTIVE did not clear after STOP");
    if (stop_count != 1)
      $fatal(1, "Expected one STOP edge, observed %0d", stop_count);

    // NACK handling: leave SDA released during the address ACK bit.
    issue_command(32'd1);
    wait_done();
    issue_command(32'd5);
    wait_done();
    mmio_read(8'h04, status_value);
    if (!status_value[2])
      $fatal(1, "Missing target ACK did not set NACK status");
    issue_command(32'd2);
    wait_done();

    // A target holding SCL low prevents START and must trigger timeout.
    slave_scl_drive_low = 1'b1;
    issue_command(32'd1);
    wait_done();
    mmio_read(8'h04, status_value);
    if (!status_value[3] || status_value[0])
      $fatal(1, "Stuck-low SCL did not produce a clean timeout, STATUS=%h", status_value);
    slave_scl_drive_low = 1'b0;

    // Timeout IRQ is level-sensitive; W1C clears the pending source.
    if (!irq)
      $fatal(1, "Timeout interrupt was not asserted while enabled");
    mmio_write(8'h20, 32'h0000000E);
    if (irq)
      $fatal(1, "IRQ did not deassert after clearing timeout status");

    $display("PASS I2C MMIO master: START, repeated START, STOP, 7-bit address W/R, MSB-first WRITE/READ, ACK/NACK, clock stretching, timeout and IRQ W1C");
    $finish;
  end

  initial begin
    #2_000_000;
    $fatal(1, "Global I2C testbench timeout");
  end
endmodule
