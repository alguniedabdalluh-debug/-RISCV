`timescale 1ns/1ps
module tb_fpga_demo_top;
  logic clk = 1'b0;
  logic reset_n = 1'b1;
  logic ext_irq = 1'b0;
  logic [7:0] led;
  integer cycles;

  rv32_fpga_demo_top dut (
    .clk(clk), .reset_n(reset_n), .ext_irq(ext_irq),
    .led(led)
  );

  always #5 clk = ~clk;

  initial begin
    // Generate a real active-low reset edge; declaration initialization alone
    // is not guaranteed to trigger an asynchronous-reset event in simulation.
    #1 reset_n = 1'b0;
    #1;
    if (dut.core_reset_n !== 1'b0)
      $fatal(1, "Asynchronous reset assertion did not reach the core");
    #15 reset_n = 1'b1;
    #1;
    if (dut.core_reset_n !== 1'b0)
      $fatal(1, "Core reset released before a clock edge");
    @(posedge clk);
    #1;
    if (dut.core_reset_n !== 1'b0)
      $fatal(1, "Core reset released after only one synchronization stage");
    @(posedge clk);
    #1;
    if (dut.core_reset_n !== 1'b1)
      $fatal(1, "Core reset did not release after two clock edges");

    cycles = 0;
    while ((dut.retired_count_debug < 18) && (cycles < 100)) begin
      @(posedge clk);
      cycles = cycles + 1;
    end
    @(negedge clk);

    if (dut.retired_count_debug < 18)
      $fatal(1, "Timeout: firmware did not retire all 18 expected instructions");
    if (dut.u_core.x[0] !== 32'd0)
      $fatal(1, "Architectural x0 register changed: %h", dut.u_core.x[0]);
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
    if (dut.u_core.x[6] !== 32'h8000fffc)
      $fatal(1, "ADDI upper RAM address failed: got %h", dut.u_core.x[6]);
    if (dut.u_core.x[7] !== 32'd12)
      $fatal(1, "RAM last-word LW failed: got %h", dut.u_core.x[7]);
    if (dut.dmem[16383] !== 32'd12)
      $fatal(1, "RAM last-word SW failed: %h", dut.dmem[16383]);
    if (dut.u_core.x[10] !== 32'd90)
      $fatal(1, "SB/LBU byte lane test failed: %h", dut.u_core.x[10]);
    if (dut.u_core.x[12] !== 32'h000005a5)
      $fatal(1, "SH/LHU upper lane test failed: %h", dut.u_core.x[12]);
    if (dut.dmem[0] !== 32'h05a55a0c)
      $fatal(1, "Byte-lane RAM word 0 incorrect: %h", dut.dmem[0]);
    if (dut.dmem[16] !== 32'd12)
      $fatal(1, "Word 16 was unexpectedly changed by byte-lane stores: %h", dut.dmem[16]);
    if (dut.pc_debug !== 32'h80000048)
      $fatal(1, "Unexpected PC after demo program: %h", dut.pc_debug);

    // Verify reset vector and GPR reset. Data RAM is intentionally retained.
    #2 reset_n = 1'b0;
    #1;
    if (dut.core_reset_n !== 1'b0)
      $fatal(1, "Asynchronous reset assertion was not immediate");
    if (dut.pc_debug !== 32'h80000000)
      $fatal(1, "Reset vector mismatch: %h", dut.pc_debug);
    if (dut.u_core.x[1] !== 32'd0)
      $fatal(1, "GPR reset failed");
    if (dut.retired_count_debug !== 32'd0)
      $fatal(1, "Retirement counter did not reset: %0d", dut.retired_count_debug);
    if (dut.dmem[0] !== 32'h05a55a0c)
      $fatal(1, "RAM word 0 was not retained across reset: %h", dut.dmem[0]);
    if (dut.dmem[16] !== 32'd12)
      $fatal(1, "RAM word 16 was not retained across reset: %h", dut.dmem[16]);
    if (dut.dmem[16383] !== 32'd12)
      $fatal(1, "RAM last word was not retained across reset: %h", dut.dmem[16383]);

    $display("PASS FPGA demo: RV32I arithmetic, RAM boundary SW/LW, SB/LBU, SH/LHU, reset vector and RAM retention");
    $display("TRACE retired=%0d pc=%08x led=%02x", dut.retired_count_debug, dut.pc_debug, led);
    $finish;
  end

  initial begin
    #2000;
    $fatal(1, "Global simulation timeout");
  end
endmodule
