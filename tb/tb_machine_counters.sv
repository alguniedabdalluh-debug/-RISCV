`timescale 1ns/1ps
module tb_machine_counters;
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

  function automatic [31:0] enc_i(input [11:0] imm, input [4:0] rs1, input [2:0] f3, input [4:0] rd);
    enc_i = {imm, rs1, f3, rd, 7'b0010011};
  endfunction
  function automatic [31:0] enc_csr(input [11:0] csr, input [4:0] source, input [2:0] f3, input [4:0] rd);
    enc_csr = {csr, source, f3, rd, 7'b1110011};
  endfunction

  initial begin
    for (i = 0; i < 128; i = i + 1) begin
      imem[i] = 32'h00000013;
      dmem[i] = 32'b0;
    end
    imem[0]  = enc_i(12'h123, 5'd0, 3'b000, 5'd1);       // x1 = 0x123
    imem[1]  = enc_csr(12'hB00, 5'd1, 3'b001, 5'd0);    // write mcycle low
    imem[2]  = enc_csr(12'hC00, 5'd0, 3'b010, 5'd2);    // read cycle shadow
    imem[3]  = enc_i(12'h055, 5'd0, 3'b000, 5'd3);       // x3 = 0x55
    imem[4]  = enc_csr(12'hB80, 5'd3, 3'b001, 5'd0);    // write mcycle high
    imem[5]  = enc_csr(12'hC80, 5'd0, 3'b010, 5'd4);    // read cycleh shadow
    imem[6]  = enc_i(12'h05A, 5'd0, 3'b000, 5'd5);       // x5 = 0x5a
    imem[7]  = enc_csr(12'hB02, 5'd5, 3'b001, 5'd0);    // write minstret low; suppress auto increment
    imem[8]  = enc_csr(12'hC02, 5'd0, 3'b010, 5'd6);    // read minstret low-half shadow
    imem[9]  = enc_i(12'h066, 5'd0, 3'b000, 5'd7);       // x7 = 0x66
    imem[10] = enc_csr(12'hB82, 5'd7, 3'b001, 5'd0);    // write minstret high
    imem[11] = enc_csr(12'hC82, 5'd0, 3'b010, 5'd8);    // read instreth shadow
    imem[12] = 32'h0000006f;                             // stable terminal loop

    repeat (2) @(negedge clk);
    reset_n = 1'b1;
    repeat (16) @(posedge clk);
    #1;
    if (dut.mcause !== 32'b0 || trap_taken !== 1'b0)
      $fatal(1, "FAIL: legal machine counter CSR accesses raised a trap");
    if (dut.x[2] !== 32'h00000123)
      $fatal(1, "FAIL: cycle shadow did not reflect mcycle low write: %h", dut.x[2]);
    if (dut.x[4] !== 32'h00000055)
      $fatal(1, "FAIL: cycleh shadow did not reflect mcycle high write: %h", dut.x[4]);
    if (dut.x[6] !== 32'h0000005A)
      $fatal(1, "FAIL: instret shadow did not reflect mcycle low write: %h", dut.x[6]);
    if (dut.x[8] !== 32'h00000066)
      $fatal(1, "FAIL: instreth shadow did not reflect minstret high write: %h", dut.x[8]);
    if (dut.mcycle[63:32] !== 32'h00000055 || dut.mcycle[31:0] < 32'h00000123)
      $fatal(1, "FAIL: mcycle 64-bit state/write/automatic increment incorrect: %h", dut.mcycle);
    if (dut.minstret[63:32] !== 32'h00000066 || dut.minstret[31:0] < 32'h0000005A)
      $fatal(1, "FAIL: minstret 64-bit state/write/retirement behavior incorrect: %h", dut.minstret);
    if (dut.x[0] !== 32'b0 || dmem_wstrb !== 4'b0)
      $fatal(1, "FAIL: counter CSR regression violated x0 or caused memory writes");
    $display("PASS: writable mcycle/minstret 64-bit halves and read-only cycle/instret aliases");
    $finish;
  end
endmodule
