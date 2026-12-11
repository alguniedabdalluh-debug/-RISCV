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
  // Explicit ideal pull-up model: both agents can only pull LOW.
  // This is equivalent to tri1 + Z release for the open-drain BFM, but avoids
  // simulator-dependent net-strength resolution in cross-simulator runs.
  wire scl;
  wire sda;
  logic [31:0] status_value;
  logic [31:0] rx_value;
  integer start_count = 0;
  integer stop_count = 0;
  integer i;
  logic [31:0] prng;
  logic [7:0] random_byte;

  assign scl = (scl_drive_low || slave_scl_drive_low) ? 1'b0 : 1'b1;
  assign sda = (sda_drive_low || slave_sda_drive_low) ? 1'b0 : 1'b1;

  always #5 clk = ~clk;

  // START and STOP are defined only by SDA transitions while SCL is HIGH.
  // Ignore time-zero net initialization and asynchronous reset release:
  // START/STOP counters observe protocol edges only while the DUT is active.
  always @(negedge sda) begin
    if (reset_n && (scl === 1'b1)) start_count = start_count + 1;
  end
  always @(posedge sda) begin
    if (reset_n && (scl === 1'b1)) stop_count = stop_count + 1;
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

  task automatic mmio_write_strobe(
    input logic [7:0] addr,
    input logic [31:0] data,
    input logic [3:0] strobes
  );
    begin
      @(negedge clk);
      mmio_sel = 1'b1;
      mmio_we = 1'b1;
      mmio_addr = addr;
      mmio_wdata = data;
      mmio_wstrb = strobes;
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
      // Clock-stretch release may itself create the SCL rising edge. Wait
      // for the resolved HIGH level, not a future edge that can be missed
      // under a different event-region scheduler.
      wait (scl === 1'b1);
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
    $dumpfile("build/i2c_master_mmio.vcd");
    $dumpvars(0, tb_i2c_master_mmio);

    repeat (3) @(posedge clk);
    reset_n = 1'b1;
    repeat (3) @(posedge clk);

    // Register reset values and reserved-bit / byte-strobe policy.
    mmio_read(8'h00, status_value);
    if (status_value !== 32'b0)
      $fatal(1, "CTRL reset value should be zero, got %h", status_value);

    mmio_write(8'h00, 32'hFFFFFFFF);
    mmio_read(8'h00, status_value);
    if (status_value !== 32'h00000001)
      $fatal(1, "CTRL reserved bits must read as zero, got %h", status_value);

    mmio_write(8'h08, 32'hFFFFFFFF);
    mmio_read(8'h08, status_value);
    if (status_value !== 32'h000000FF)
      $fatal(1, "TXDATA must expose only bits[7:0], got %h", status_value);

    mmio_write(8'h10, 32'hFFFFFFFF);
    mmio_read(8'h10, status_value);
    if (status_value !== 32'h0000FFFF)
      $fatal(1, "CLKDIV must expose only bits[15:0], got %h", status_value);

    mmio_write(8'h14, 32'hFFFFFFFF);
    mmio_read(8'h14, status_value);
    if (status_value !== 32'h0000007F)
      $fatal(1, "TARGET must expose only seven bits, got %h", status_value);

    mmio_write(8'h1C, 32'hFFFFFFFF);
    mmio_read(8'h1C, status_value);
    if (status_value !== 32'h0000000F)
      $fatal(1, "IRQ_EN must expose only four causes, got %h", status_value);

    // TXDATA is an 8-bit register: writes to other byte lanes are ignored.
    mmio_write_strobe(8'h08, 32'h000000A5, 4'b0001);
    mmio_write_strobe(8'h08, 32'h0000FF00, 4'b0010);
    mmio_read(8'h08, status_value);
    if (status_value !== 32'h000000A5)
      $fatal(1, "TXDATA byte-strobe mask failed, got %h", status_value);
    mmio_read(8'h04, status_value);
    if (status_value[4] || irq)
      $fatal(1, "An unselected TXDATA byte lane must be ignored without CMD_ERR, STATUS=%h", status_value);

    // CLKDIV is 16-bit; byte lanes 2 and 3 must not change it.
    mmio_write(8'h10, 32'd4);
    mmio_write_strobe(8'h10, 32'h00FF0000, 4'b0100);
    mmio_read(8'h10, status_value);
    if (status_value !== 32'd4)
      $fatal(1, "CLKDIV upper reserved byte changed value, got %h", status_value);

    // CLKDIV=0 is invalid. It must retain its prior divider and raise CMD_ERR.
    mmio_write(8'h10, 32'd0);
    mmio_read(8'h10, status_value);
    if (status_value !== 32'd4)
      $fatal(1, "CLKDIV=0 must be rejected, retained value is %h", status_value);
    mmio_read(8'h04, status_value);
    if (!status_value[4] || !irq)
      $fatal(1, "CLKDIV=0 did not set CMD_ERR/IRQ, STATUS=%h", status_value);
    mmio_read(8'h20, status_value);
    if (!status_value[0] || !status_value[4])
      $fatal(1, "IRQ_STATUS must expose live IRQ_PENDING and sticky CMD_ERR, got %h", status_value);
    mmio_write(8'h20, 32'h00000010);
    mmio_read(8'h20, status_value);
    if (status_value[0] || status_value[4] || irq)
      $fatal(1, "IRQ/IRQ_PENDING did not clear after CMD_ERR W1C, IRQ_STATUS=%h", status_value);

    // Restore the intended v1 configuration.
    mmio_write(8'h00, 32'h00000001);
    mmio_write(8'h10, 32'd4);
    mmio_write(8'h14, 32'h00000050);
    mmio_write(8'h1C, 32'h0000000F);

    // Enable I2C, set short simulation timing and enable all IRQ causes.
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

    $display("INFO I2C phase: START and active bus ownership");
    // START: SDA falls while SCL is high; the controller then holds SCL low
    // and releases SDA during the active transaction.
    issue_command(32'hFFFF_FF01); // reserved CMD bits must be read back as zero
    wait_done();
    mmio_read(8'h18, status_value);
    if (status_value !== 32'h00000101)
      $fatal(1, "CMD reserved-bit mask failed, got %h", status_value);
    if (scl !== 1'b0 || sda !== 1'b1)
      $fatal(1, "START did not enter active-low SCL / released-SDA state");
    if (start_count != 1)
      $fatal(1, "Expected one START edge, observed %0d", start_count);
    mmio_read(8'h04, status_value);
    if (!status_value[5])
      $fatal(1, "BUS_ACTIVE status did not assert after START");

    // Configuration registers are locked while the bus is owned.
    mmio_write(8'h14, 32'h00000040);
    mmio_read(8'h14, status_value);
    if (status_value !== 32'h00000050)
      $fatal(1, "TARGET changed during active transfer, got %h", status_value);
    mmio_read(8'h04, status_value);
    if (!status_value[4] || !irq)
      $fatal(1, "TARGET update while BUS_ACTIVE did not raise CMD_ERR, STATUS=%h", status_value);
    mmio_write(8'h20, 32'h00000012); // clear CMD_ERR + sticky DONE
    if (irq)
      $fatal(1, "IRQ did not clear after active TARGET write rejection");

    mmio_write(8'h10, 32'd3);
    mmio_read(8'h10, status_value);
    if (status_value !== 32'd4)
      $fatal(1, "CLKDIV changed during active transfer, got %h", status_value);
    mmio_read(8'h04, status_value);
    if (!status_value[4])
      $fatal(1, "CLKDIV update while BUS_ACTIVE did not raise CMD_ERR");
    mmio_write(8'h20, 32'h00000010);

    $display("INFO I2C phase: address write and clock stretch");
    // Send the programmed 7-bit address plus W bit (0x50 << 1 = 0xA0).
    // The target stretches SCL during the ACK clock.
    fork
      begin
        issue_command(32'd5);
        slave_receive_and_ack(8'hA0, 12);
      end
      begin
        // Synchronize to a known bit cell of the address-byte transfer. This
        // removes any race between command issue and the BUSY observation.
        wait ((dut.state == 5'd11) && (dut.bit_count == 4'd2));
        if (dut.busy !== 1'b1)
          $fatal(1, "FSM entered WRITE_LOW without BUSY asserted");
        // A TXDATA update during this in-flight byte must be rejected.
        mmio_write(8'h08, 32'h000000EE);
        #1;
        if (dut.cmd_err_status !== 1'b1)
          $fatal(1, "TXDATA write during BUSY did not set internal CMD_ERR");
        if (dut.tx_reg !== 8'hA5)
          $fatal(1, "TXDATA register changed during BUSY, got %02h", dut.tx_reg);
      end
    join
    wait_done();
    mmio_read(8'h08, status_value);
    if (status_value !== 32'h000000A5)
      $fatal(1, "TXDATA changed during BUSY, got %h", status_value);
    mmio_read(8'h04, status_value);
    if (status_value[2] || status_value[3] || !status_value[4] || !irq)
      $fatal(1, "Address ACK/clock stretch or BUSY write-reject status incorrect, STATUS=%h", status_value);
    mmio_write(8'h20, 32'h00000012); // clear DONE + CMD_ERR from expected rejected write
    if (irq)
      $fatal(1, "IRQ remained asserted after clearing BUSY write-reject status");

    $display("INFO I2C phase: payload byte write");
    // Write a payload byte without STOP; the bus must remain active.
    mmio_write(8'h08, 32'h000000A5);
    fork
      issue_command(32'd3);
      slave_receive_and_ack(8'hA5, 0);
    join
    wait_done();
    if (scl !== 1'b0 || sda !== 1'b1)
      $fatal(1, "Byte completion incorrectly released the bus / generated STOP");

    $display("INFO I2C phase: repeated START blocked by stuck SDA");
    // A repeated START is not valid while the target still holds SDA LOW.
    // The master must wait for SDA release and time out rather than reporting
    // a successful START without the required HIGH-to-LOW SDA transition.
    begin : repeated_start_sda_stuck_regression
      integer starts_before_stuck_sda;
      starts_before_stuck_sda = start_count;
      slave_sda_drive_low = 1'b1;
      issue_command(32'd1);
      wait_done();
      mmio_read(8'h04, status_value);
      if (!status_value[3] || status_value[5] ||
          (start_count != starts_before_stuck_sda))
        $fatal(1, "Repeated START must time out without SDA release; STATUS=%h STARTs=%0d before=%0d",
               status_value, start_count, starts_before_stuck_sda);

      // Release SDA while SCL is held LOW, then release SCL. This avoids
      // synthesizing an accidental STOP edge in the testbench recovery.
      slave_scl_drive_low = 1'b1;
      slave_sda_drive_low = 1'b0;
      repeat (3) @(posedge clk);
      slave_scl_drive_low = 1'b0;
      repeat (3) @(posedge clk);
      mmio_write(8'h20, 32'h0000000A); // W1C: DONE + TIMEOUT

      // A fresh START must work after the timed-out transaction is released.
      issue_command(32'd1);
      wait_done();
      mmio_read(8'h04, status_value);
      if (!status_value[5] || status_value[3] ||
          (start_count != starts_before_stuck_sda + 1))
        $fatal(1, "START recovery after stuck-SDA timeout failed; STATUS=%h STARTs=%0d",
               status_value, start_count);
    end

    $display("INFO I2C phase: repeated START and address read");
    // Repeated START followed by the programmed address plus R bit (0xA1).
    issue_command(32'd1);
    wait_done();
    if (start_count != 3)
      $fatal(1, "Repeated START after timeout recovery not detected; start_count=%0d", start_count);

    fork
      issue_command(32'd6);
      slave_receive_and_ack(8'hA1, 0);
    join
    wait_done();

    $display("INFO I2C phase: receive and ACK byte");
    // Receive one byte and ACK because another byte follows.
    fork
      issue_command(32'h00000104);
      slave_send_byte(8'h5A, 1'b1);
    join
    wait_done();
    mmio_read(8'h0C, rx_value);
    if (rx_value[7:0] !== 8'h5A)
      $fatal(1, "Read data mismatch: expected 5A, got %h", rx_value);

    $display("INFO I2C phase: receive final byte and NACK");
    // Receive the final byte and NACK it as required before STOP.
    fork
      issue_command(32'h00000004);
      slave_send_byte(8'hC3, 1'b0);
    join
    wait_done();
    mmio_read(8'h0C, rx_value);
    if (rx_value[7:0] !== 8'hC3)
      $fatal(1, "Second read data mismatch: expected C3, got %h", rx_value);

    $display("INFO I2C phase: STOP timeout and recovery");
    // A STOP is not complete until both released open-drain lines resolve HIGH.
    // Hold SDA LOW through STOP_RELEASE and ensure the controller times out
    // rather than clearing BUS_ACTIVE without a physical STOP edge.
    begin : stop_sda_stuck_regression
      integer stops_before_stuck_sda;
      stops_before_stuck_sda = stop_count;
      slave_sda_drive_low = 1'b1;
      issue_command(32'd2);
      wait_done();
      mmio_read(8'h04, status_value);
      if (!status_value[3] || status_value[5] ||
          (stop_count != stops_before_stuck_sda))
        $fatal(1, "STOP must time out without SDA release; STATUS=%h STOPs=%0d before=%0d",
               status_value, stop_count, stops_before_stuck_sda);

      // Release SDA while SCL is held LOW to avoid an artificial STOP edge.
      slave_scl_drive_low = 1'b1;
      slave_sda_drive_low = 1'b0;
      repeat (3) @(posedge clk);
      slave_scl_drive_low = 1'b0;
      repeat (3) @(posedge clk);
      mmio_write(8'h20, 32'h0000000A); // W1C: DONE + TIMEOUT

      // Bus ownership was dropped on timeout; recover with a fresh START.
      issue_command(32'd1);
      wait_done();
      mmio_read(8'h04, status_value);
      if (!status_value[5] || status_value[3])
        $fatal(1, "Fresh START after STOP timeout did not recover; STATUS=%h", status_value);
    end

    $display("INFO I2C phase: successful STOP");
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

    $display("INFO I2C phase: deterministic 16-byte random write stress");
    // Deterministic 16-byte pseudo-random write stress with byte scoreboard.
    // Seed is fixed so any failing vector can be reproduced exactly.
    issue_command(32'd1);
    wait_done();
    fork
      issue_command(32'd5);
      slave_receive_and_ack(8'hA0, 0);
    join
    wait_done();
    prng = 32'hC0FFEE17;
    $display("INFO I2C random write seed=C0FFEE17 count=16");
    for (i = 0; i < 16; i = i + 1) begin
      prng = prng ^ (prng << 13);
      prng = prng ^ (prng >> 17);
      prng = prng ^ (prng << 5);
      random_byte = prng[7:0];
      mmio_write(8'h08, {24'b0, random_byte});
      fork
        issue_command(32'd3);
        slave_receive_and_ack(random_byte, 0);
      join
      wait_done();
      mmio_read(8'h04, status_value);
      if (status_value[2] || status_value[3] || status_value[4])
        $fatal(1, "Random byte %0d failed, value=%02h STATUS=%h", i, random_byte, status_value);
    end
    issue_command(32'd2);
    wait_done();

    $display("INFO I2C phase: NACK handling");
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

    $display("INFO I2C phase: stuck-SCL timeout");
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
    mmio_write(8'h20, 32'h0000001E);
    if (irq)
      $fatal(1, "IRQ did not deassert after clearing all sticky causes");

    $display("INFO I2C phase: active-byte timeout abort");
    // Timeout during an active address-byte high phase must abort the
    // transaction, release the controller's open-drain outputs, clear BUS_ACTIVE,
    // and permit a clean new START/STOP after the target releases SCL.
    issue_command(32'd1);
    wait_done();
    issue_command(32'd5);
    wait (dut.state == 5'd12); // ST_WRITE_HIGH: controller has released SCL.
    slave_scl_drive_low = 1'b1;
    wait (dut.timeout_status === 1'b1);
    #1;
    if (dut.busy !== 1'b0 || dut.bus_active !== 1'b0 ||
        dut.scl_drive_low !== 1'b0 || dut.sda_drive_low !== 1'b0)
      $fatal(1, "Active-byte timeout did not abort and release the master outputs");
    if (dut.done_status !== 1'b1 || !irq)
      $fatal(1, "Active-byte timeout did not latch DONE/TIMEOUT interrupt");
    slave_scl_drive_low = 1'b0;
    repeat (3) @(posedge clk);
    if (scl !== 1'b1 || sda !== 1'b1)
      $fatal(1, "Bus did not return high after timed-out target released SCL");
    mmio_read(8'h04, status_value);
    if (!status_value[3] || status_value[0] || status_value[5])
      $fatal(1, "Active-byte timeout status/BUSY/BUS_ACTIVE incorrect: %h", status_value);
    mmio_write(8'h20, 32'h0000000A); // W1C: DONE + TIMEOUT
    if (irq)
      $fatal(1, "Timeout/DONE IRQ did not clear after W1C");
    issue_command(32'd1);
    wait_done();
    issue_command(32'd2);
    wait_done();
    mmio_write(8'h20, 32'h00000002); // Clear STOP completion.
    if (irq)
      $fatal(1, "Completion IRQ remained asserted after recovery STOP/W1C");

    $display("INFO I2C phase: reset mid-byte");
    // Reset during an active byte must asynchronously release both open-drain
    // outputs and clear all peripheral state without a forced STOP sequence.
    issue_command(32'd1);
    wait_done();
    mmio_write(8'h08, 32'h0000003C);
    issue_command(32'd3);
    @(negedge scl);
    @(negedge clk);
    reset_n = 1'b0;
    repeat (2) @(posedge clk);
    #1;
    if (scl !== 1'b1 || sda !== 1'b1)
      $fatal(1, "Reset during transfer failed to release SDA/SCL");
    reset_n = 1'b1;
    repeat (4) @(posedge clk);
    mmio_read(8'h04, status_value);
    if (status_value !== 32'b0 || irq)
      $fatal(1, "Reset during transfer did not clear status/IRQ, STATUS=%h", status_value);

    $display("PASS I2C MMIO master: masks/strobes, START/repeated START/STOP, 7-bit address W/R, byte scoreboard, 16 seeded writes, ACK/NACK, clock stretching, idle and active-byte timeout recovery, IRQ W1C and mid-byte reset");
    $finish;
  end

  initial begin
    #5_000_000;
    $fatal(1, "Global I2C testbench timeout: state=%0d busy=%b scl=%b sda=%b starts=%0d stops=%0d", dut.state, dut.busy, scl, sda, start_count, stop_count);
  end
endmodule
