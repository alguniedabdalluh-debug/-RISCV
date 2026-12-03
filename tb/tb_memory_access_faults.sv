`timescale 1ns/1ps
module tb_memory_access_faults;
  logic clk = 1'b0;
  logic reset_n = 1'b1;
  logic ext_irq = 1'b0;
  logic imem_access_fault, dmem_access_fault;
  logic [31:0] imem_addr, imem_rdata, dmem_addr, dmem_wdata, dmem_rdata;
  logic [3:0] dmem_wstrb;
  logic trap_taken;
  logic [31:0] pc_debug, retire_count_debug;
  logic [31:0] imem [0:127];
  logic [31:0] dmem [0:127];
  integer i, lane;

  rv32im_zicsr_singlecycle_core dut(.*);
  always #5 clk = ~clk;

  // These test memories contain 128 words (512 bytes).
  assign imem_access_fault = (imem_addr >= 32'h00000200);
  assign dmem_access_fault = (dmem_addr >= 32'h00000200);

  always_comb begin
    imem_rdata = 32'h00000013;
    if (!imem_access_fault)
      imem_rdata = imem[imem_addr[8:2]];
    dmem_rdata = 32'b0;
    if (!dmem_access_fault)
      dmem_rdata = dmem[dmem_addr[8:2]];
  end

  always_ff @(posedge clk) begin
    if (reset_n && !dmem_access_fault)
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

  function automatic [31:0] enc_s(
    input [11:0] imm, input [4:0] rs2, input [4:0] rs1,
    input [2:0] f3
  );
    enc_s = {imm[11:5], rs2, rs1, f3, imm[4:0], 7'b0100011};
  endfunction

  function automatic [31:0] enc_j(input [20:0] imm, input [4:0] rd);
    enc_j = {imm[20], imm[10:1], imm[11], imm[19:12], rd, 7'b1101111};
  endfunction

  function automatic [31:0] enc_csr(
    input [11:0] csr, input [4:0] source,
    input [2:0] f3, input [4:0] rd
  );
    enc_csr = {csr, source, f3, rd, 7'b1110011};
  endfunction

  task automatic initialize_memories;
    begin
      for (i = 0; i < 128; i = i + 1) begin
        imem[i] = 32'h00000013;
        dmem[i] = 32'b0;
      end
      imem[64] = 32'h0000006f;
    end
  endtask

  task automatic pulse_reset;
    begin
      reset_n = 1'b0;
      ext_irq = 1'b0;
      repeat (2) @(negedge clk);
      reset_n = 1'b1;
    end
  endtask

  task automatic configure_mtvec;
    begin
      imem[0] = enc_i(12'd256, 5'd0, 3'b000, 5'd31, 7'b0010011);
      imem[1] = enc_csr(12'h305, 5'd31, 3'b001, 5'd0);
    end
  endtask

  task automatic wait_for_trap;
    begin
      repeat (10) @(posedge clk);
      #1;
      if (pc_debug !== 32'h00000100)
        $fatal(1, "FAIL: access fault did not redirect to mtvec; pc=%h", pc_debug);
      if (dut.x[0] !== 32'b0 || dmem_wstrb !== 4'b0)
        $fatal(1, "FAIL: access fault allowed an architectural side effect");
    end
  endtask

  initial begin
    // Instruction access fault: JAL reaches the first address beyond IMEM.
    initialize_memories();
    configure_mtvec();
    imem[2] = enc_j(21'd504, 5'd0); // PC=8 plus 504 -> 0x200.
    pulse_reset();
    wait_for_trap();
    if (dut.mcause !== 32'd1 || dut.mepc !== 32'h00000200 ||
        dut.mtval !== 32'h00000200)
      $fatal(1, "FAIL: instruction access-fault metadata incorrect: cause=%h mepc=%h mtval=%h",
             dut.mcause, dut.mepc, dut.mtval);
    $display("PASS: instruction access fault cause=1 and mtval=fetch address");

    // Load access fault: out-of-range LW must not write its destination.
    initialize_memories();
    configure_mtvec();
    imem[2] = enc_i(12'd512, 5'd0, 3'b000, 5'd1, 7'b0010011);
    imem[3] = enc_i(12'd0, 5'd1, 3'b010, 5'd2, 7'b0000011);
    pulse_reset();
    wait_for_trap();
    if (dut.mcause !== 32'd5 || dut.mepc !== 32'd12 ||
        dut.mtval !== 32'h00000200 || dut.x[2] !== 32'b0)
      $fatal(1, "FAIL: load access fault metadata/rd suppression incorrect");
    $display("PASS: load access fault cause=5 and rd suppression");

    // Store access fault: a rejected SW must not commit byte strobes.
    initialize_memories();
    configure_mtvec();
    imem[2] = enc_i(12'd512, 5'd0, 3'b000, 5'd1, 7'b0010011);
    imem[3] = enc_i(12'd85, 5'd0, 3'b000, 5'd2, 7'b0010011);
    imem[4] = enc_s(12'd0, 5'd2, 5'd1, 3'b010);
    pulse_reset();
    wait_for_trap();
    if (dut.mcause !== 32'd7 || dut.mepc !== 32'd16 ||
        dut.mtval !== 32'h00000200 || dmem[0] !== 32'b0)
      $fatal(1, "FAIL: store access fault committed side effect or bad metadata");
    $display("PASS: store access fault cause=7 and store suppression");

    // Misalignment wins over access fault when an access is both invalid and misaligned.
    initialize_memories();
    configure_mtvec();
    imem[2] = enc_i(12'd513, 5'd0, 3'b000, 5'd1, 7'b0010011);
    imem[3] = enc_i(12'd0, 5'd1, 3'b001, 5'd2, 7'b0000011);
    pulse_reset();
    wait_for_trap();
    if (dut.mcause !== 32'd4 || dut.mepc !== 32'd12 ||
        dut.mtval !== 32'h00000201 || dut.x[2] !== 32'b0)
      $fatal(1, "FAIL: load misalignment did not take priority over access fault");
    $display("PASS: misalignment cause=4 retains priority over access fault");

    // Illegal instruction encoding wins over bus access fault.
    initialize_memories();
    configure_mtvec();
    imem[2] = enc_i(12'd512, 5'd0, 3'b000, 5'd1, 7'b0010011);
    imem[3] = enc_i(12'd0, 5'd1, 3'b011, 5'd2, 7'b0000011);
    pulse_reset();
    wait_for_trap();
    if (dut.mcause !== 32'd2 || dut.mepc !== 32'd12 ||
        dut.mtval !== imem[3] || dut.x[2] !== 32'b0)
      $fatal(1, "FAIL: illegal load encoding did not take priority over access fault");
    $display("PASS: illegal-instruction cause=2 retains priority over access fault");

    $display("PASS: all five memory access-fault and priority scenarios");
    $finish;
  end

  initial begin
    #10000;
    $fatal(1, "Global memory access-fault regression timeout");
  end
endmodule
