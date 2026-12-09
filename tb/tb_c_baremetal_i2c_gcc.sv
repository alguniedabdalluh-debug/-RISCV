`timescale 1ns/1ps
module tb_c_baremetal_i2c_gcc;
  localparam integer CLK_PERIOD_NS = 20;
  localparam integer BAUD_CYCLES = 16;
  localparam logic [31:0] PASS_MAGIC = 32'hC0DEC0DE;
  logic clk = 1'b0, reset_n = 1'b0, ext_irq = 1'b0, uart_rx = 1'b1;
  wire uart_tx, scl_drive_low, sda_drive_low;
  wire [7:0] led;
  wire [31:0] pc_debug, retired_count_debug;
  wire trap_debug, i2c_irq_debug, uart_irq_debug, core_irq_debug;
  wire sensor_sda_drive_low;
  logic sensor_done;
  tri1 scl, sda;
  integer trap_count = 0, frame_index, bit_index, timeout_cycles;
  reg [7:0] sampled_byte;
  reg [7:0] expected_message [0:14];

  assign scl = scl_drive_low ? 1'b0 : 1'bz;
  assign sda = (sda_drive_low || sensor_sda_drive_low) ? 1'b0 : 1'bz;
  always #(CLK_PERIOD_NS/2) clk = ~clk;
  always @(posedge clk) if (trap_debug) trap_count = trap_count + 1;

  rv32_mmio_i2c_demo_top #(
    .RESET_PC(32'h80000000), .DMEM_BASE(32'h90000000),
    .IMEM_WORDS(512), .IMEM_INIT_WORDS(512), .DMEM_WORDS(64),
    .CLK_HZ(50_000_000), .I2C_HZ(100_000), .I2C_TIMEOUT_CYCLES(100_000),
    .UART_BAUD_RATE(3_125_000),
    .IMEM_INIT_FILE("build/c_baremetal_i2c/imem.hex"),
    .DMEM_INIT_FILE("build/c_baremetal_i2c/dmem.hex")
  ) dut (
    .clk(clk), .reset_n(reset_n), .ext_irq(ext_irq),
    .scl_in(scl), .sda_in(sda), .uart_rx(uart_rx), .uart_tx(uart_tx),
    .scl_drive_low(scl_drive_low), .sda_drive_low(sda_drive_low),
    .led(led), .pc_debug(pc_debug), .retired_count_debug(retired_count_debug),
    .trap_debug(trap_debug), .i2c_irq_debug(i2c_irq_debug),
    .uart_irq_debug(uart_irq_debug), .core_irq_debug(core_irq_debug)
  );

  i2c_sensor_register_bfm u_sensor (
    .scl(scl), .sda(sda), .sda_drive_low(sensor_sda_drive_low), .done(sensor_done)
  );

  initial begin
    $dumpfile("build/c_baremetal_i2c_gcc.vcd");
    $dumpvars(0, tb_c_baremetal_i2c_gcc);
    expected_message[0]="R"; expected_message[1]="V"; expected_message[2]="3";
    expected_message[3]="2"; expected_message[4]=" "; expected_message[5]="I";
    expected_message[6]="2"; expected_message[7]="C"; expected_message[8]=" ";
    expected_message[9]="P"; expected_message[10]="A"; expected_message[11]="S";
    expected_message[12]="S"; expected_message[13]=8'h0D; expected_message[14]=8'h0A;

    repeat (5) @(posedge clk);
    reset_n = 1'b1;
    /* Sensor BFM observes START/address/pointer/repeated-START/read/NACK/STOP. */
    wait(sensor_done === 1'b1);

    for (frame_index=0; frame_index<15; frame_index=frame_index+1) begin
      @(negedge uart_tx);
      #(BAUD_CYCLES * CLK_PERIOD_NS * 3 / 2);
      sampled_byte=8'h00;
      for (bit_index=0; bit_index<8; bit_index=bit_index+1) begin
        sampled_byte[bit_index]=uart_tx;
        #(BAUD_CYCLES * CLK_PERIOD_NS);
      end
      if (uart_tx !== 1'b1) $fatal(1,"C/I2C UART stop bit failure frame=%0d pc=%08x",frame_index,pc_debug);
      if (sampled_byte !== expected_message[frame_index])
        $fatal(1,"C/I2C UART byte[%0d]: got=%02x expected=%02x",frame_index,sampled_byte,expected_message[frame_index]);
    end

    timeout_cycles=0;
    while ((dut.dmem[16] !== PASS_MAGIC) && (timeout_cycles < 20000)) begin
      @(posedge clk);
      timeout_cycles=timeout_cycles+1;
    end
    if (dut.dmem[16] !== PASS_MAGIC)
      $fatal(1,"C/I2C did not publish PASS: marker=%08x pc=%08x retired=%0d traps=%0d",dut.dmem[16],pc_debug,retired_count_debug,trap_count);

    if (dut.dmem[17] !== 32'h0000005A) $fatal(1,"Sensor value mismatch: %08x",dut.dmem[17]);
    if (dut.dmem[18] !== 32'hB17E4A68) $fatal(1,"C MUL mismatch: %08x",dut.dmem[18]);
    if (dut.dmem[19] !== 32'h001003D0) $fatal(1,"C DIVU mismatch: %08x",dut.dmem[19]);
    if (dut.dmem[20] !== 32'h00000108) $fatal(1,"C REMU mismatch: %08x",dut.dmem[20]);
    if (dut.dmem[21][5:0] !== 6'b000000) $fatal(1,"I2C STATUS flags remain: %08x",dut.dmem[21]);
    if (dut.dmem[22][4:0] !== 5'b00000) $fatal(1,"I2C IRQ_STATUS not cleared: %08x",dut.dmem[22]);
    if (dut.dmem[23][0] !== 1'b0 || dut.dmem[23][1] !== 1'b1 || dut.dmem[23][2] !== 1'b0 || dut.dmem[23][5] !== 1'b1)
      $fatal(1,"UART busy/ready/RX_VALID/TX_DONE mismatch: %08x",dut.dmem[23]);
    if (dut.dmem[23][7] || dut.dmem[23][6] || dut.dmem[23][4] || dut.dmem[23][3])
      $fatal(1,"UART error status set: %08x",dut.dmem[23]);
    if (dut.dmem[24] !== 32'h12345678 || dut.dmem[25] !== 32'h00000123 || dut.dmem[26] !== 32'h0000005A)
      $fatal(1,"Scratch DMEM scoreboard mismatch");
    if (trap_count != 1) $fatal(1,"Expected exactly one I2C DONE interrupt, got %0d",trap_count);
    if (dut.u_core.mcause !== 32'h8000000B) $fatal(1,"Expected MEIP mcause, got %08x",dut.u_core.mcause);
    if (dut.u_core.mstatus[3] !== 1'b1) $fatal(1,"MRET did not restore MIE");
    if (dut.u_core.ext_irq_sync !== 1'b0 || i2c_irq_debug !== 1'b0 || core_irq_debug !== 1'b0)
      $fatal(1,"I2C interrupt source did not deassert after W1C/MRET");
    if (trap_debug !== 1'b0) $fatal(1,"Trap remained asserted after ISR");
    if (dut.u_i2c.bus_active !== 1'b0 || scl !== 1'b1 || sda !== 1'b1)
      $fatal(1,"I2C bus was not released after STOP");

    $display("PASS C BARE-METAL I2C GCC: sensor=0x5A, START/WRITE/RESTART/READ/NACK/STOP, DONE IRQ/W1C/MRET, 15 UART bytes, no trap loss; retired=%0d",retired_count_debug);
    $finish;
  end

  initial begin
    #20_000_000;
    $display("FAIL C bare-metal I2C timeout pc=%08x retired=%0d traps=%0d sensor_done=%0b",pc_debug,retired_count_debug,trap_count,sensor_done);
    $fatal(1);
  end
endmodule
