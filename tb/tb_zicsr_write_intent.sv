`timescale 1ns/1ps
module tb_zicsr_write_intent;
  logic imem_access_fault = 1'b0;
  logic dmem_access_fault = 1'b0;
  logic clk = 0, reset_n = 0, ext_irq = 0;
  logic [31:0] imem_addr, imem_rdata, dmem_addr, dmem_wdata, dmem_rdata;
  logic [3:0] dmem_wstrb;
  logic trap_taken;
  logic [31:0] pc_debug, retire_count_debug;
  logic [31:0] imem [0:127];
  logic [31:0] dmem [0:127];
  integer i;

  rv32im_zicsr_singlecycle_core dut(.*);
  always #5 clk = ~clk;

  always @* begin
    imem_rdata = imem[imem_addr[8:2]];
    dmem_rdata = dmem[dmem_addr[8:2]];
  end

  always @(posedge clk) begin
    if (reset_n)
      for (integer lane = 0; lane < 4; lane = lane + 1)
        if (dmem_wstrb[lane])
          dmem[dmem_addr[8:2]][8*lane +: 8] <= dmem_wdata[8*lane +: 8];
  end

  function automatic [31:0] enc_i(
    input [11:0] imm, input [4:0] rs1, input [2:0] f3, input [4:0] rd
  );
    enc_i = {imm, rs1, f3, rd, 7'b0010011};
  endfunction

  function automatic [31:0] enc_csr(
    input [11:0] csr, input [4:0] source, input [2:0] f3, input [4:0] rd
  );
    enc_csr = {csr, source, f3, rd, 7'b1110011};
  endfunction

  task automatic initialize_program;
    begin
      for (i = 0; i < 128; i = i + 1) begin
        imem[i] = 32'h00000013; // NOP
        dmem[i] = 32'b0;
      end
      // x3 is deliberately a non-x0 register whose architectural value is zero.
      imem[0] = enc_i(12'd0, 5'd0, 3'b000, 5'd3);
      imem[1] = enc_i(12'd256, 5'd0, 3'b000, 5'd1);
      imem[2] = enc_csr(12'h305, 5'd1, 3'b001, 5'd0); // mtvec = 0x100
      imem[64] = 32'h0000006f; // JAL x0,0: park after any expected trap
    end
  endtask

  task automatic check_denied_write(
    input logic [31:0] attempted_instruction,
    input [1023:0] test_name
  );
    begin
      reset_n = 1'b0;
      ext_irq = 1'b0;
      initialize_program();
      imem[3] = attempted_instruction;
      repeat (2) @(negedge clk);
      reset_n = 1'b1;
      repeat (8) @(posedge clk);
      #1;
      if (dut.x[3] !== 32'b0)
        $fatal(1, "FAIL %0s: source x3 was not zero", test_name);
      if (dut.mcause !== 32'd2)
        $fatal(1, "FAIL %0s: expected illegal-instruction cause 2, got %h", test_name, dut.mcause);
      if (dut.mepc !== 32'd12)
        $fatal(1, "FAIL %0s: expected mepc=0x0000000c, got %h", test_name, dut.mepc);
      if (dut.mtval !== attempted_instruction)
        $fatal(1, "FAIL %0s: mtval did not preserve attempted CSR instruction", test_name);
      if (pc_debug !== 32'h00000100)
        $fatal(1, "FAIL %0s: trap did not redirect to mtvec", test_name);
      if (dut.x[18] !== 32'b0)
        $fatal(1, "FAIL %0s: rd was modified by a faulting CSR operation", test_name);
      if (dmem_wstrb !== 4'b0000)
        $fatal(1, "FAIL %0s: faulting CSR operation generated a memory write", test_name);
      $display("PASS: %0s", test_name);
    end
  endtask

  task automatic check_zero_source_suppression;
    begin
      reset_n = 1'b0;
      ext_irq = 1'b0;
      initialize_program();
      imem[3] = enc_csr(12'hC00, 5'd0, 3'b010, 5'd18); // CSRRS x18,mcycle,x0
      imem[4] = enc_csr(12'hC00, 5'd0, 3'b011, 5'd19); // CSRRC x19,mcycle,x0
      imem[5] = enc_csr(12'hC00, 5'd0, 3'b110, 5'd20); // CSRRSI x20,mcycle,0
      imem[6] = enc_csr(12'hC00, 5'd0, 3'b111, 5'd21); // CSRRCI x21,mcycle,0
      imem[7] = enc_i(12'd9, 5'd0, 3'b000, 5'd22);     // sentinel after legal reads
      repeat (2) @(negedge clk);
      reset_n = 1'b1;
      repeat (10) @(posedge clk);
      #1;
      if (dut.mcause !== 32'b0)
        $fatal(1, "FAIL: x0/zimm=0 read-only CSR accesses must not trap");
      if (dut.x[22] !== 32'd9)
        $fatal(1, "FAIL: execution did not continue after suppressed CSR writes");
      if (dut.x[0] !== 32'b0)
        $fatal(1, "FAIL: x0 changed");
      $display("PASS: x0 and zimm=0 suppress CSRRS/CSRRC write attempts");
    end
  endtask

  initial begin
    check_zero_source_suppression();
    check_denied_write(
      enc_csr(12'hC00, 5'd3, 3'b010, 5'd18),
      "CSRRS with rs1=x3 and x3=0 still attempts a read-only CSR write"
    );
    check_denied_write(
      enc_csr(12'hC00, 5'd3, 3'b011, 5'd18),
      "CSRRC with rs1=x3 and x3=0 still attempts a read-only CSR write"
    );
    check_denied_write(
      enc_csr(12'hC00, 5'd1, 3'b110, 5'd18),
      "CSRRSI with nonzero zimm attempts a read-only CSR write"
    );
    check_denied_write(
      enc_csr(12'hC00, 5'd1, 3'b111, 5'd18),
      "CSRRCI with nonzero zimm attempts a read-only CSR write"
    );
    check_denied_write(
      enc_csr(12'hC80, 5'd3, 3'b010, 5'd18),
      "CSRRS with rs1=x3 and x3=0 attempts a read-only cycleh write"
    );
    check_denied_write(
      enc_csr(12'hC02, 5'd3, 3'b011, 5'd18),
      "CSRRC with rs1=x3 and x3=0 attempts a read-only instret write"
    );
    check_denied_write(
      enc_csr(12'hC82, 5'd3, 3'b010, 5'd18),
      "CSRRS with rs1=x3 and x3=0 attempts a read-only instreth write"
    );
    $display("PASS: CSR write-intent regression completed all eight scenarios");
    $finish;
  end
endmodule
