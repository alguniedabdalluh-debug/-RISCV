`timescale 1ns/1ps
module tb_c_baremetal_gcc;
  localparam integer CLK_PERIOD_NS = 10;
  localparam integer BAUD_CYCLES = 16;
  localparam logic [31:0] PASS_MAGIC = 32'hC0DEC0DE;

  logic clk = 1'b0;
  logic reset_n = 1'b0;
  logic ext_irq = 1'b0;
  logic scl_in = 1'b1;
  logic sda_in = 1'b1;
  logic uart_rx = 1'b1;
  wire uart_tx;
  wire scl_drive_low;
  wire sda_drive_low;
  wire [7:0] led;
  wire [31:0] pc_debug;
  wire [31:0] retired_count_debug;
  wire trap_debug;
  wire i2c_irq_debug;
  wire uart_irq_debug;
  wire core_irq_debug;

  integer frame_index;
  integer bit_index;
  integer timeout_cycles;
  reg [7:0] sampled_byte;
  reg [7:0] expected_message [0:12];

  always #(CLK_PERIOD_NS/2) clk = ~clk;

  rv32_mmio_i2c_demo_top #(
    .RESET_PC(32'h80000000),
    .DMEM_BASE(32'h90000000),
    .IMEM_WORDS(128),
    .IMEM_INIT_WORDS(128),
    .DMEM_WORDS(64),
    .CLK_HZ(50_000_000),
    .I2C_HZ(100_000),
    .UART_BAUD_RATE(3_125_000),
    .IMEM_INIT_FILE("build/c_baremetal/imem.hex"),
    .DMEM_INIT_FILE("build/c_baremetal/dmem.hex")
  ) dut (
    .clk(clk), .reset_n(reset_n), .ext_irq(ext_irq),
    .scl_in(scl_in), .sda_in(sda_in), .uart_rx(uart_rx),
    .uart_tx(uart_tx), .scl_drive_low(scl_drive_low),
    .sda_drive_low(sda_drive_low), .led(led),
    .pc_debug(pc_debug), .retired_count_debug(retired_count_debug),
    .trap_debug(trap_debug), .i2c_irq_debug(i2c_irq_debug),
    .uart_irq_debug(uart_irq_debug), .core_irq_debug(core_irq_debug)
  );

  initial begin
    $dumpfile("build/c_baremetal_gcc.vcd");
    $dumpvars(0, tb_c_baremetal_gcc);
    expected_message[0]  = "R";
    expected_message[1]  = "V";
    expected_message[2]  = "3";
    expected_message[3]  = "2";
    expected_message[4]  = " ";
    expected_message[5]  = "C";
    expected_message[6]  = " ";
    expected_message[7]  = "P";
    expected_message[8]  = "A";
    expected_message[9]  = "S";
    expected_message[10] = "S";
    expected_message[11] = 8'h0D;
    expected_message[12] = 8'h0A;

    repeat (5) @(posedge clk);
    reset_n = 1'b1;

    /* The image sends its C banner through the actual UART TX pin. */
    for (frame_index = 0; frame_index < 13; frame_index = frame_index + 1) begin
      @(negedge uart_tx);
      #(BAUD_CYCLES * CLK_PERIOD_NS * 3 / 2);
      sampled_byte = 8'h00;
      for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1) begin
        sampled_byte[bit_index] = uart_tx;
        #(BAUD_CYCLES * CLK_PERIOD_NS);
      end
      if (uart_tx !== 1'b1) begin
        $display("FAIL C bare-metal UART stop bit, frame=%0d", frame_index);
        $fatal(1);
      end
      if (sampled_byte !== expected_message[frame_index]) begin
        $display("FAIL C bare-metal UART byte[%0d]: got=0x%02x expected=0x%02x", frame_index, sampled_byte, expected_message[frame_index]);
        $fatal(1);
      end
    end

    timeout_cycles = 0;
    while ((dut.dmem[16] !== PASS_MAGIC) && (timeout_cycles < 20000)) begin
      @(posedge clk);
      timeout_cycles = timeout_cycles + 1;
    end

    if (dut.dmem[16] !== PASS_MAGIC) begin
      $display("FAIL C bare-metal program did not publish PASS; result[0]=0x%08x pc=0x%08x retired=%0d trap=%0b", dut.dmem[16], pc_debug, retired_count_debug, trap_debug);
      $fatal(1);
    end
    if (dut.dmem[17] !== 32'hB17E4A68) $fatal(1, "C MUL mismatch: 0x%08x", dut.dmem[17]);
    if (dut.dmem[18] !== 32'h001003D0) $fatal(1, "C DIVU mismatch: 0x%08x", dut.dmem[18]);
    if (dut.dmem[19] !== 32'h00000108) $fatal(1, "C REMU mismatch: 0x%08x", dut.dmem[19]);
    if (dut.dmem[20][1] !== 1'b1 || dut.dmem[20][5] !== 1'b1)
      $fatal(1, "UART not ready/TX_DONE not set at completion: STATUS=0x%08x", dut.dmem[20]);
    if (dut.dmem[20][7:6] !== 2'b00)
      $fatal(1, "UART configuration/overrun error: STATUS=0x%08x", dut.dmem[20]);
    if (dut.dmem[24] !== 32'h12345678) $fatal(1, "C DMEM input A mismatch: 0x%08x", dut.dmem[24]);
    if (dut.dmem[25] !== 32'h00000123) $fatal(1, "C DMEM input B mismatch: 0x%08x", dut.dmem[25]);
    if (trap_debug !== 1'b0) $fatal(1, "Unexpected trap during C bare-metal run");

    $display("PASS C BARE-METAL GCC: 13 UART bytes, DMEM data load/store, RV32M MUL/DIVU/REMU, PASS marker, retired=%0d", retired_count_debug);
    $finish;
  end

  initial begin
    #5_000_000;
    $display("FAIL C bare-metal regression timeout: pc=0x%08x retired=%0d", pc_debug, retired_count_debug);
    $fatal(1);
  end
endmodule
