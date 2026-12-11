`timescale 1ns/1ps
module tb_uart_mmio;
  localparam integer CLKS_PER_BIT = 16;
  localparam logic [15:0] EXPECTED_BAUD_DIV = 16'(CLKS_PER_BIT);
  logic clk=0, reset_n=0, mmio_sel=0, mmio_we=0;
  logic [7:0] mmio_addr=0;
  logic [31:0] mmio_wdata=0, mmio_rdata;
  logic [3:0] mmio_wstrb=0;
  logic uart_rx=1, uart_tx, irq;
  logic [31:0] value;
  integer i;

  uart_mmio #(.CLK_HZ(160_000), .BAUD_RATE(10_000)) dut(.*);
  always #5 clk=~clk;

  task automatic write_reg(input [7:0] address,input [31:0] data);
    begin
      @(negedge clk); mmio_sel=1; mmio_we=1; mmio_addr=address;
      mmio_wdata=data; mmio_wstrb=4'b0001;
      @(negedge clk); mmio_sel=0; mmio_we=0; mmio_wstrb=0;
    end
  endtask

  task automatic read_reg(input [7:0] address,output [31:0] data);
    begin
      @(negedge clk); mmio_sel=1; mmio_we=0; mmio_addr=address;
      #1 data=mmio_rdata;
      @(negedge clk); mmio_sel=0;
    end
  endtask

  task automatic host_send_div(input [7:0] data,input bit good_stop,input integer cycles);
    begin
      @(negedge clk); uart_rx=1'b0;
      repeat(cycles) @(negedge clk);
      for(integer b=0;b<8;b=b+1) begin
        uart_rx=data[b];
        repeat(cycles) @(negedge clk);
      end
      uart_rx=good_stop ? 1'b1 : 1'b0;
      repeat(cycles) @(negedge clk);
      uart_rx=1'b1;
      repeat(cycles) @(negedge clk);
    end
  endtask

  task automatic host_send(input [7:0] data,input bit good_stop);
    host_send_div(data,good_stop,CLKS_PER_BIT);
  endtask

  task automatic host_receive(output [7:0] data);
    begin
      if (uart_tx !== 1'b0) @(negedge uart_tx);
      repeat(CLKS_PER_BIT/2) @(negedge clk);
      if(uart_tx!==1'b0) $fatal(1,"UART TX start bit not low at midpoint");
      for(integer b=0;b<8;b=b+1) begin
        repeat(CLKS_PER_BIT) @(negedge clk);
        data[b]=uart_tx;
      end
      repeat(CLKS_PER_BIT) @(negedge clk);
      if(uart_tx!==1'b1) $fatal(1,"UART TX stop bit not high");
    end
  endtask

  task automatic expect_rx_byte(input [7:0] expected);
    begin
      host_send(expected,1'b1);
      read_reg(8'h04,value);
      if(value[2]!==1'b1) $fatal(1,"RX_VALID missing for byte %02h",expected);
      read_reg(8'h00,value);
      if(value[7:0]!==expected)
        $fatal(1,"RX byte mismatch: expected=%02h got=%02h",expected,value[7:0]);
    end
  endtask


  // Send two 8N1 frames with only the required stop bit between them.
  // There is no additional idle-bit delay between the frames.
  task automatic host_send_pair_back_to_back(
    input logic [7:0] first_byte,
    input logic [7:0] second_byte,
    input integer cycles
  );
    integer b;
    begin
      @(negedge clk); uart_rx=1'b0;
      repeat(cycles) @(negedge clk);
      for(b=0;b<8;b=b+1) begin
        uart_rx=first_byte[b];
        repeat(cycles) @(negedge clk);
      end
      uart_rx=1'b1; // exactly one stop bit
      repeat(cycles) @(negedge clk);
      uart_rx=1'b0; // immediately begin the next frame
      repeat(cycles) @(negedge clk);
      for(b=0;b<8;b=b+1) begin
        uart_rx=second_byte[b];
        repeat(cycles) @(negedge clk);
      end
      uart_rx=1'b1;
      repeat(cycles) @(negedge clk);
      repeat(cycles) @(negedge clk);
    end
  endtask

  task automatic apply_uart_reset;
    begin
      @(negedge clk);
      mmio_sel=1'b0; mmio_we=1'b0; mmio_wstrb=4'b0000;
      mmio_addr=8'b0; mmio_wdata=32'b0; uart_rx=1'b1;
      reset_n=1'b0;
      repeat(3) @(negedge clk);
      if(uart_tx!==1'b1 || dut.tx_line!==1'b1 || dut.tx_busy!==1'b0)
        $fatal(1,"UART reset did not force TX to idle-high");
      if(dut.tx_state!==2'b00 || dut.rx_state!==3'b000)
        $fatal(1,"UART reset did not return TX/RX state machines to IDLE");
      if(dut.rx_sync!==1'b1 || dut.rx_meta!==1'b1)
        $fatal(1,"UART reset did not initialize the RX synchronizer to idle-high");
      if(dut.rx_valid || dut.rx_overrun_sticky || dut.frame_error_sticky ||
         dut.tx_done_sticky || dut.config_error_sticky || dut.tx_overrun_sticky || irq)
        $fatal(1,"UART reset did not clear RX/TX status, sticky causes and IRQ");
      if(dut.ctrl_reg!==2'b00 || dut.irq_en_reg!==3'b000 ||
         dut.baud_div_reg!==EXPECTED_BAUD_DIV)
        $fatal(1,"UART reset configuration defaults are incorrect");
      if(dut.rx_shift!==8'b0 || dut.rx_data_reg!==8'b0 || dut.tx_shift!==8'b0)
        $fatal(1,"UART reset did not clear RX/TX data registers");
      reset_n=1'b1;
      repeat(3) @(negedge clk);
    end
  endtask

  task automatic configure_uart_after_reset;
    begin
      write_reg(8'h08,CLKS_PER_BIT);
      write_reg(8'h0C,32'd3);
      write_reg(8'h10,32'h00000007);
    end
  endtask

  task automatic abort_rx_mid_frame_then_reset;
    begin
      // Start a frame, clock four data bits, then abort before the stop bit.
      @(negedge clk); uart_rx=1'b0;
      repeat(CLKS_PER_BIT) @(negedge clk);
      uart_rx=1'b1; repeat(CLKS_PER_BIT) @(negedge clk);
      uart_rx=1'b0; repeat(CLKS_PER_BIT) @(negedge clk);
      uart_rx=1'b1; repeat(CLKS_PER_BIT) @(negedge clk);
      uart_rx=1'b0; repeat(CLKS_PER_BIT) @(negedge clk);
      apply_uart_reset();
      repeat(2*CLKS_PER_BIT) @(negedge clk);
      if(dut.rx_valid || irq)
        $fatal(1,"Aborted partial RX frame escaped reset as data or IRQ");
    end
  endtask

  initial begin
    $dumpfile("build/uart_mmio.vcd");
    $dumpvars(0,tb_uart_mmio);
    repeat(4) @(negedge clk); reset_n=1;
    write_reg(8'h0C,32'd3);       // Enable TX and RX.
    write_reg(8'h08,CLKS_PER_BIT);
    // IRQ_EN implements only RX, TX_DONE and aggregate error (bits 0..2).
    // Reserved bits [7:3] must not persist in the register readback.
    write_reg(8'h10,32'h000000F8);
    read_reg(8'h10,value);
    if(value!==32'b0 || dut.irq_en_reg!==3'b000 || irq)
      $fatal(1,"IRQ_EN reserved bits [7:3] were not masked: readback=%h",value);
    write_reg(8'h10,32'h00000007); // RX/TX/error interrupts.
    read_reg(8'h10,value);
    if(value!==32'h00000007) $fatal(1,"IRQ_EN implemented bits readback mismatch: %h",value);
    if(dut.baud_div_reg!==EXPECTED_BAUD_DIV) $fatal(1,"BAUD_DIV write mismatch");

    // TX bit order and timing, plus TX_DONE IRQ/W1C.
    write_reg(8'h00,32'h000000A5);
    if(!dut.tx_busy || uart_tx!==1'b0) $fatal(1,"TX did not launch");
    host_receive(value[7:0]);
    if(value[7:0]!==8'hA5) $fatal(1,"TX byte mismatch: %02h",value[7:0]);
    wait(dut.tx_done_sticky === 1'b1);
    read_reg(8'h04,value);
    if(value[5]!==1'b1 || !irq) $fatal(1,"TX_DONE/IRQ not asserted");
    write_reg(8'h14,32'h00000002);
    read_reg(8'h04,value);
    if(value[5]!==1'b0) $fatal(1,"TX_DONE W1C failed");

    // Directed RX vectors are consumed one at a time to avoid intentional overrun.
    expect_rx_byte(8'h00);
    expect_rx_byte(8'hFF);
    expect_rx_byte(8'h55);
    expect_rx_byte(8'hAA);
    expect_rx_byte(8'h80);
    expect_rx_byte(8'h01);
    if(irq) $fatal(1,"RX IRQ remained asserted after DATA reads");

    // An unread byte is preserved and the next frame raises RX_OVERRUN.
    host_send(8'h12,1'b1); host_send(8'h34,1'b1);
    read_reg(8'h04,value);
    if(!value[2] || !value[3] || !irq)
      $fatal(1,"RX overrun/IRQ not asserted");
    read_reg(8'h00,value);
    if(value[7:0]!==8'h12) $fatal(1,"Unread RX data was overwritten");
    write_reg(8'h14,32'h00000004);
    read_reg(8'h04,value);
    if(value[3]!==1'b0) $fatal(1,"RX_OVERRUN W1C failed");

    // A low stop bit must set the sticky framing-error status. The
    // receiver must wait for the line to return high and must not treat the
    // remaining low part of the malformed frame as a fresh start bit.
    host_send(8'hC3,1'b0);
    repeat(12*CLKS_PER_BIT) @(negedge clk);
    read_reg(8'h04,value);
    if(!value[4] || !irq) $fatal(1,"Framing error was not detected");
    if(value[2]) $fatal(1,"Malformed stop bit generated a phantom RX byte");
    write_reg(8'h14,32'h00000008);

    // A short start glitch must not create RX_VALID.
    @(negedge clk); uart_rx=1'b0;
    repeat(3) @(negedge clk);
    uart_rx=1'b1;
    repeat(CLKS_PER_BIT) @(negedge clk);
    read_reg(8'h04,value);
    if(value[2]) $fatal(1,"Short start glitch generated RX_VALID");

    // A DATA write while TX is busy is rejected without changing the frame.
    write_reg(8'h00,32'h0000005A);
    fork
      host_receive(value[7:0]);
      begin
        repeat(2) @(negedge clk);
        write_reg(8'h00,32'h000000A5);
      end
    join
    wait(dut.tx_done_sticky === 1'b1);
    if(value[7:0]!==8'h5A) $fatal(1,"TX busy write changed active frame");
    read_reg(8'h04,value);
    if(!value[7]) $fatal(1,"TX overrun was not flagged");
    // Clear both TX_OVERRUN (bit 5) and the TX_DONE generated by the
    // completed first frame (bit 1). The back-to-back RX checks below require
    // an IRQ baseline with no unrelated sticky TX cause.
    write_reg(8'h14,32'h00000022);
    read_reg(8'h04,value);
    if(value[7] || value[5] || irq)
      $fatal(1,"TX_OVERRUN/TX_DONE W1C baseline cleanup failed: %h",value);

    // Writes to reserved upper MMIO byte lanes are diagnosed, not silently
    // accepted as valid register fields. Unselected lanes remain ignored.
    @(negedge clk); mmio_sel=1; mmio_we=1; mmio_addr=8'h0C;
    mmio_wdata=32'h01000000; mmio_wstrb=4'b0100;
    @(negedge clk); mmio_sel=0; mmio_we=0; mmio_wstrb=0;
    read_reg(8'h04,value);
    if(!value[6]) $fatal(1,"Selected non-zero reserved byte lane was not flagged");
    write_reg(8'h14,32'h00000010);

    // Minimum supported divider is eight system clocks per bit. Exercise
    // the receiver at the low end to validate synchronizer phase compensation.
    write_reg(8'h08,32'd8);
    host_send_div(8'hC9,1'b1,8);
    read_reg(8'h04,value);
    if(!value[2]) $fatal(1,"RX_VALID missing at minimum baud divider");
    read_reg(8'h00,value);
    if(value[7:0]!==8'hC9) $fatal(1,"Minimum-divider RX mismatch: %02h",value[7:0]);

    // Invalid (too small) divisor is rejected and leaves config error sticky.
    write_reg(8'h08,32'd7);
    read_reg(8'h04,value);
    if(!value[6]) $fatal(1,"Invalid BAUD_DIV was not rejected");
    write_reg(8'h14,32'h00000010);


    // Back-to-back RX: the second START follows the first STOP immediately.
    // Consume each byte as soon as RX_VALID asserts so the test checks framing,
    // ordering and IRQ clear/reassert without intentionally causing overrun.
    write_reg(8'h08,CLKS_PER_BIT);
    write_reg(8'h0C,32'd3);
    write_reg(8'h10,32'h00000007);
    fork
      host_send_pair_back_to_back(8'h96,8'h69,CLKS_PER_BIT);
      begin
        wait(dut.rx_valid===1'b1);
        // rx_valid is updated by a nonblocking assignment; allow the
        // continuous IRQ expression to settle before sampling it. This avoids
        // an active/NBA scheduling race that differs between simulators.
        #1;
        if(!irq) $fatal(1,"First back-to-back RX byte did not assert IRQ");
        read_reg(8'h00,value);
        if(value[7:0]!==8'h96)
          $fatal(1,"First back-to-back RX byte mismatch: %02h",value[7:0]);
        if(dut.rx_valid || irq)
          $fatal(1,"First back-to-back DATA read did not clear RX_VALID/IRQ");
        wait(dut.rx_valid===1'b1);
        #1;
        if(!irq) $fatal(1,"Second back-to-back RX byte did not reassert IRQ");
        read_reg(8'h00,value);
        if(value[7:0]!==8'h69)
          $fatal(1,"Second back-to-back RX byte mismatch: %02h",value[7:0]);
      end
    join
    read_reg(8'h04,value);
    if(value[2] || value[3] || value[4] || irq)
      $fatal(1,"Back-to-back RX left stale valid/error/IRQ state: %h",value);

    // RX reset-abort: reset during a partial frame; a fresh valid frame must
    // be received normally after restoring BAUD_DIV, CTRL and IRQ_EN.
    abort_rx_mid_frame_then_reset();
    configure_uart_after_reset();
    expect_rx_byte(8'h6D);
    read_reg(8'h04,value);
    if(value[3] || value[4] || irq)
      $fatal(1,"RX did not recover cleanly after mid-frame reset: %h",value);

    // TX reset-abort: interrupt an active frame, require idle-high and no
    // false TX_DONE/IRQ, then prove a newly launched frame is intact.
    write_reg(8'h00,32'h000000A6);
    repeat(4*CLKS_PER_BIT) @(negedge clk);
    if(!dut.tx_busy)
      $fatal(1,"TX reset-abort stimulus did not reach TX_BUSY");
    apply_uart_reset();
    repeat(12*CLKS_PER_BIT) @(negedge clk);
    read_reg(8'h04,value);
    if(uart_tx!==1'b1 || dut.tx_busy || value[5] || irq)
      $fatal(1,"Aborted TX frame produced non-idle output, TX_DONE or IRQ");
    configure_uart_after_reset();
    write_reg(8'h00,32'h00000096);
    host_receive(value[7:0]);
    if(value[7:0]!==8'h96)
      $fatal(1,"TX recovery byte mismatch after mid-frame reset: %02h",value[7:0]);
    wait(dut.tx_done_sticky===1'b1);
    read_reg(8'h04,value);
    if(!value[5] || !irq)
      $fatal(1,"Recovered TX did not produce TX_DONE/IRQ");
    write_reg(8'h14,32'h00000002);
    read_reg(8'h04,value);
    if(value[5] || irq)
      $fatal(1,"Recovered TX_DONE W1C did not clear IRQ");

    $display("PASS UART MMIO: 8N1 TX/RX, LSB-first, back-to-back RX, mid-frame RX/TX reset abort and recovery, RX read-to-clear, overrun, framing error, glitch rejection, TX busy rejection, BAUD validation and IRQ/W1C");
    $finish;
  end

  initial begin
    #5_000_000;
    $fatal(1,"UART regression timeout");
  end
endmodule
