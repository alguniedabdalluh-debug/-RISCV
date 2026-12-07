`timescale 1ns/1ps
module tb_fpga_demo_top;
  logic clk = 1'b0, reset_n = 1'b1, ext_irq = 1'b0;
  logic [7:0] led;
  integer cycles;

  rv32_fpga_demo_top dut (.clk(clk), .reset_n(reset_n), .ext_irq(ext_irq), .led(led));
  always #5 clk = ~clk;

  initial begin
    if (dut.IMEM_WORDS != 64 || dut.DMEM_WORDS != 64)
      $fatal(1, "Compact demo memory parameters must both be 64 words");

    #1 reset_n = 1'b0;
    #1;
    if (dut.core_reset_n !== 1'b0) $fatal(1, "Asynchronous reset assertion did not reach the core");
    #15 reset_n = 1'b1;
    #1;
    if (dut.core_reset_n !== 1'b0) $fatal(1, "Core reset released before a clock edge");
    @(posedge clk); #1;
    if (dut.core_reset_n !== 1'b0) $fatal(1, "Core reset released after only one synchronization stage");
    @(posedge clk); #1;
    if (dut.core_reset_n !== 1'b1) $fatal(1, "Core reset did not release after two clock edges");

    cycles = 0;
    while ((dut.retired_count_debug < 18) && (cycles < 100)) begin
      @(posedge clk); cycles = cycles + 1;
    end
    @(negedge clk);

    if (dut.retired_count_debug < 18) $fatal(1, "Timeout: firmware did not retire all 18 expected instructions");
    if (dut.u_core.x[0] !== 32'd0) $fatal(1, "Architectural x0 changed: %h", dut.u_core.x[0]);
    if (dut.u_core.x[1] !== 32'd5) $fatal(1, "ADDI x1 failed: %h", dut.u_core.x[1]);
    if (dut.u_core.x[2] !== 32'd7) $fatal(1, "ADDI x2 failed: %h", dut.u_core.x[2]);
    if (dut.u_core.x[3] !== 32'd12) $fatal(1, "ADD failed: %h", dut.u_core.x[3]);
    if (dut.dmem[16] !== 32'd12) $fatal(1, "SW word 16 failed: %h", dut.dmem[16]);
    if (dut.u_core.x[4] !== 32'd12) $fatal(1, "LW word 16 failed: %h", dut.u_core.x[4]);
    if (dut.u_core.x[5] !== 32'd0) $fatal(1, "Load-result check failed: %h", dut.u_core.x[5]);
    if (dut.u_core.x[6] !== 32'h800000fc) $fatal(1, "Final RAM address failed: %h", dut.u_core.x[6]);
    if (dut.u_core.x[7] !== 32'd12) $fatal(1, "Final-word LW failed: %h", dut.u_core.x[7]);
    if (dut.dmem[63] !== 32'd12) $fatal(1, "Final-word SW failed: %h", dut.dmem[63]);
    if (dut.u_core.x[10] !== 32'd90) $fatal(1, "SB/LBU lane test failed: %h", dut.u_core.x[10]);
    if (dut.u_core.x[12] !== 32'h000005a5) $fatal(1, "SH/LHU lane test failed: %h", dut.u_core.x[12]);
    if (dut.dmem[0] !== 32'h05a55a0c) $fatal(1, "RAM word 0 incorrect: %h", dut.dmem[0]);
    if (dut.dmem[16] !== 32'd12) $fatal(1, "Word 16 unexpectedly changed: %h", dut.dmem[16]);
    if (dut.pc_debug !== 32'h80000048) $fatal(1, "Unexpected PC: %h", dut.pc_debug);

    #2 reset_n = 1'b0; #1;
    if (dut.core_reset_n !== 1'b0) $fatal(1, "Asynchronous reset assertion was not immediate");
    if (dut.pc_debug !== 32'h80000000) $fatal(1, "Reset vector mismatch: %h", dut.pc_debug);
    if (dut.u_core.x[1] !== 32'd0) $fatal(1, "GPR reset failed");
    if (dut.retired_count_debug !== 32'd0) $fatal(1, "Retirement counter did not reset: %0d", dut.retired_count_debug);
    if (dut.dmem[0] !== 32'h05a55a0c) $fatal(1, "RAM word 0 was not retained: %h", dut.dmem[0]);
    if (dut.dmem[16] !== 32'd12) $fatal(1, "RAM word 16 was not retained: %h", dut.dmem[16]);
    if (dut.dmem[63] !== 32'd12) $fatal(1, "RAM final word was not retained: %h", dut.dmem[63]);

    $display("PASS FPGA compact demo: 64-word logic ROM/RAM, arithmetic, final-word SW/LW, byte/halfword lanes, reset and RAM retention");
    $display("TRACE retired=%0d pc=%08x led=%02x", dut.retired_count_debug, dut.pc_debug, led);
    $finish;
  end

  initial begin
    #2000; $fatal(1, "Global simulation timeout");
  end
endmodule
