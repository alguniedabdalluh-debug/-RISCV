`timescale 1ns/1ps
module tb_fpga_demo_top;
  logic clk = 1'b0;
  logic reset_n = 1'b0;
  logic ext_irq = 1'b0;
  logic [7:0] led;
  logic [31:0] pc_debug, retired_count_debug;
  integer cycles;

  rv32_fpga_demo_top dut (
    .clk(clk), .reset_n(reset_n), .ext_irq(ext_irq),
    .led(led), .pc_debug(pc_debug),
    .retired_count_debug(retired_count_debug)
  );

  always #5 clk = ~clk;

  initial begin
    $dumpfile("build/fpga_demo.vcd");
    $dumpvars(0,
      tb_fpga_demo_top.clk, tb_fpga_demo_top.reset_n,
      tb_fpga_demo_top.pc_debug, tb_fpga_demo_top.retired_count_debug,
      tb_fpga_demo_top.led, tb_fpga_demo_top.dut.u_core.pc,
      tb_fpga_demo_top.dut.u_core.insn,
      tb_fpga_demo_top.dut.dmem_addr, tb_fpga_demo_top.dut.dmem_wdata,
      tb_fpga_demo_top.dut.dmem_wstrb, tb_fpga_demo_top.dut.dmem_rdata);

    // Allow the asynchronous reset to settle, then release it away from an edge.
    #17 reset_n = 1'b1;

    cycles = 0;
    while ((retired_count_debug < 16) && (cycles < 100)) begin
      @(posedge clk);
      cycles = cycles + 1;
    end
    @(negedge clk);

    if (retired_count_debug < 16)
      $fatal(1, "Timeout: firmware did not retire seven instructions");
    if (dut.u_core.x[1] !== 32'd5)
      $fatal(1, "ADDI x1 failed: got %h", dut.u_core.x[1]);
    if (dut.u_core.x[2] !== 32'd7)
      $fatal(1, "ADDI x2 failed: got %h", dut.u_core.x[2]);
    if (dut.u_core.x[3] !== 32'd12)
      $fatal(1, "ADD failed: got %h", dut.u_core.x[3]);
    if (dut.dmem[16] !== 32'd12)
      $fatal(1, "SW failed: dmem[16]=%h", dut.dmem[16]);
    if (dut.u_core.x[4] !== 32'd12)
      $fatal(1, "LW failed: got %h", dut.u_core.x[4]);
    if (dut.u_core.x[5] !== 32'd0)
      $fatal(1, "ADDI result failed: got %h", dut.u_core.x[5]);
    if (dut.u_core.x[6] !== 32'h80000ffc)
      $fatal(1, "ADDI upper RAM address failed: got %h", dut.u_core.x[6]);
    if (dut.u_core.x[7] !== 32'd12)
      $fatal(1, "RAM last-word LW failed: got %h", dut.u_core.x[7]);
    if (dut.dmem[16383] !== 32'd12)
      $fatal(1, "RAM last-word SW failed: %h", dut.dmem[16383]);
    if (dut.u_core.x[10] !== 32'd90)
      $fatal(1, "SB/LBU byte lane test failed: %h", dut.u_core.x[10]);
    if (dut.u_core.x[12] !== 32'h000005a5)
      $fatal(1, "SH/LHU upper lane test failed: %h", dut.u_core.x[12]);
    if (dut.dmem[16] !== 32'h05a55a0c)
      $fatal(1, "Byte-lane RAM contents incorrect: %h", dut.dmem[16]);
    if (pc_debug !== 32'h80000040)
      $fatal(1, "Unexpected PC after demo program: %h", pc_debug);

    // Verify reset vector and GPR reset. Data RAM is intentionally retained.
    #2 reset_n = 1'b0;
    #1;
    if (pc_debug !== 32'h80000000)
      $fatal(1, "Reset vector mismatch: %h", pc_debug);
    if (dut.u_core.x[1] !== 32'd0)
      $fatal(1, "GPR reset failed");
    if (dut.dmem[16] !== 32'd12)
      $fatal(1, "Data memory unexpectedly changed during core reset");

    $display("PASS FPGA demo: RV32I arithmetic, RAM boundary SW/LW, SB/LBU, SH/LHU, reset vector and RAM retention");
    $display("TRACE retired=%0d pc=%08x led=%02x", retired_count_debug, pc_debug, led);
    $finish;
  end

  initial begin
    #2000;
    $fatal(1, "Global simulation timeout");
  end
endmodule
