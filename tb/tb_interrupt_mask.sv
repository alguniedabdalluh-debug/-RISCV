`timescale 1ns/1ps
// Regression for the two-flop external-interrupt synchronizer, MEIE and global MIE
// masking, trap stacking, level deassertion, and MRET return behavior.
module tb_interrupt_mask;
  logic imem_access_fault = 1'b0;
  logic dmem_access_fault = 1'b0;
  logic clk = 0;
  logic reset_n = 0;
  logic ext_irq = 0;
  logic [31:0] imem_addr, imem_rdata;
  logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
  logic [3:0] dmem_wstrb;
  logic trap_taken;
  logic [31:0] pc_debug, retire_count_debug;
  logic [31:0] imem [0:127];
  logic [31:0] dmem [0:127];
  integer i, lane;

  rv32im_zicsr_singlecycle_core dut(.*);
  always #5 clk = ~clk;

  always @* begin
    imem_rdata = imem[imem_addr[8:2]];
    dmem_rdata = dmem[dmem_addr[8:2]];
  end

  always @(posedge clk) begin
    if (reset_n)
      for (lane = 0; lane < 4; lane = lane + 1)
        if (dmem_wstrb[lane])
          dmem[dmem_addr[8:2]][8*lane +: 8] <= dmem_wdata[8*lane +: 8];
  end

  function automatic [31:0] enc_i(
    input [11:0] imm, input [4:0] rs1, input [2:0] f3,
    input [4:0] rd, input [6:0] opcode
  );
    enc_i = {imm, rs1, f3, rd, opcode};
  endfunction

  function automatic [31:0] enc_csr(
    input [11:0] csr, input [4:0] rs1,
    input [2:0] f3, input [4:0] rd
  );
    enc_csr = {csr, rs1, f3, rd, 7'b1110011};
  endfunction

  task automatic check(input bit condition, input [255:0] message);
    if (!condition) begin
      $display("FAIL: %0s pc=%08x", message, pc_debug);
      $fatal(1);
    end
  endtask

  initial begin
    for (i = 0; i < 128; i = i + 1) begin
      imem[i] = 32'h00000013; // NOP
      dmem[i] = 32'b0;
    end

    // Configure direct trap vector while leaving MEIE and global MIE clear.
    imem[0] = enc_i(12'h100, 5'd0, 3'b000, 5'd1, 7'b0010011); // ADDI x1,256
    imem[1] = enc_csr(12'h305, 5'd1, 3'b001, 5'd0);           // CSRRW mtvec
    imem[2] = enc_i(12'd0, 5'd0, 3'b000, 5'd1, 7'b0010011);   // ADDI x1,0
    imem[3] = enc_csr(12'h304, 5'd1, 3'b001, 5'd0);           // CSRRW mie,x1 -> MEIE=0
    imem[4] = 32'h00000013;                                   // NOP
    imem[5] = 32'h0000006f;                                   // JAL x0,0

    // Keep several cycles in the self-loop so the external IRQ synchronizer
    // is fully asserted while global MIE is still clear.
    imem[64] = 32'h00000013;
    imem[65] = 32'h00000013;
    imem[66] = 32'h00000013;
    imem[67] = 32'h00000013;
    imem[68] = 32'h30200073;                                  // MRET

    #12 reset_n = 1;
    wait (pc_debug == 32'd20);
    repeat (3) @(posedge clk);
    #1;
    check(dut.mie[11] === 1'b0, "MEIE initially masked");
    check(dut.mstatus[3] === 1'b0, "global MIE initially masked");

    ext_irq = 1;
    repeat (5) @(posedge clk);
    #1;
    check(dut.ext_irq_sync === 1'b1, "external IRQ reaches synchronized pending state");
    check(trap_taken === 1'b0, "MEIE masks synchronized external IRQ");
    check(pc_debug == 32'd20, "MEIE-masked IRQ does not redirect PC");

    // Enable MEIE while the request is pending; global MIE must still mask it.
    imem[5] = {20'h00001, 5'd1, 7'b0110111};                  // LUI x1,1
    imem[6] = enc_i(12'h800, 5'd1, 3'b000, 5'd1, 7'b0010011); // ADDI x1,-2048 => 0x800
    imem[7] = enc_csr(12'h304, 5'd1, 3'b001, 5'd0);           // CSRRW mie
    imem[8] = 32'h0000006f;                                   // JAL x0,0
    wait (pc_debug == 32'd32);
    repeat (5) @(posedge clk);
    #1;
    check(dut.mie[11] === 1'b1, "MEIE enabled while IRQ is pending");
    check(dut.mstatus[3] === 1'b0, "global MIE remains masked");
    check(trap_taken === 1'b0, "global MIE masks IRQ when MEIE is enabled");
    check(pc_debug == 32'd32, "globally masked IRQ does not redirect PC");

    // Enable global MIE using a real CSR instruction while the IRQ remains pending.
    imem[8] = enc_i(12'd8, 5'd0, 3'b000, 5'd1, 7'b0010011); // ADDI x1,8
    imem[9] = enc_csr(12'h300, 5'd1, 3'b001, 5'd0);         // CSRRW mstatus
    imem[10] = 32'h0000006f;                                // JAL x0,0
    wait (trap_taken === 1'b1);
    @(posedge clk);
    #1;
    check(pc_debug == 32'h00000100, "direct-mode interrupt vector");
    check(dut.mepc == 32'd40, "interrupt saves next instruction PC");
    check(dut.mcause == 32'h8000000b, "machine external interrupt cause");
    check(dut.mstatus[3] === 1'b0 && dut.mstatus[7] === 1'b1,
          "interrupt stacks MIE into MPIE");
    check(dut.mstatus[12:11] == 2'b11, "trap records Machine previous privilege");

    // Deassert the level. Four handler instructions allow both synchronizer
    // stages to settle before MRET restores global interrupt enable.
    ext_irq = 0;
    wait (pc_debug == 32'h00000110);
    @(posedge clk);
    #1;
    check(pc_debug == 32'd40, "MRET returns to interrupted instruction");
    check(dut.mstatus[3] === 1'b1, "MRET restores global MIE");
    check(dut.mstatus[7] === 1'b1, "MRET sets MPIE");
    check(dut.mstatus[12:11] == 2'b11, "MRET retains Machine-only MPP");
    check(dut.ext_irq_sync === 1'b0, "deasserted IRQ reaches synchronized input");

    repeat (5) @(posedge clk);
    #1;
    check(trap_taken === 1'b0, "deasserted IRQ does not retrigger after MRET");
    check(pc_debug == 32'd40, "execution remains at post-return loop");
    $display("PASS: external IRQ synchronization, MEIE/global masking, trap stacking, deassertion, and MRET");
    $finish;
  end
endmodule
