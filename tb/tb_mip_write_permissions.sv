`timescale 1ns/1ps
module tb_mip_write_permissions;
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

  task automatic initialize;
    begin
      for (i = 0; i < 128; i = i + 1) begin
        imem[i] = 32'h00000013;
        dmem[i] = 32'b0;
      end
      imem[64] = 32'h0000006f;
    end
  endtask

  initial begin
    // Phase 1: all MIP fields are read-only in this platform configuration.
    // Writes remain legal at the CSR level and are ignored at the field level.
    reset_n = 1'b0;
    ext_irq = 1'b0;
    initialize();
    imem[0] = enc_i(12'hfff, 5'd0, 3'b000, 5'd1);       // x1 = -1
    imem[1] = enc_csr(12'h344, 5'd1, 3'b010, 5'd0);    // CSRRS x0,mip,x1
    imem[2] = enc_csr(12'h344, 5'd1, 3'b011, 5'd0);    // CSRRC x0,mip,x1
    imem[3] = enc_csr(12'h344, 5'd1, 3'b110, 5'd0);    // CSRRSI x0,mip,1
    imem[4] = enc_csr(12'h344, 5'd1, 3'b111, 5'd0);    // CSRRCI x0,mip,1
    imem[5] = enc_csr(12'h344, 5'd1, 3'b001, 5'd0);    // CSRRW x0,mip,x1
    imem[6] = enc_csr(12'h344, 5'd0, 3'b010, 5'd6);    // read MIP
    imem[7] = enc_i(12'd7, 5'd0, 3'b000, 5'd7);        // sentinel
    repeat (2) @(negedge clk);
    reset_n = 1'b1;
    repeat (12) @(posedge clk);
    #1;
    if (dut.mcause !== 32'b0)
      $fatal(1, "FAIL: writes to read-only MIP fields must not raise illegal-instruction");
    if (dut.x[6] !== 32'b0 || dut.x[7] !== 32'd7)
      $fatal(1, "FAIL: MIP writes changed readback or prevented forward progress");

    // Phase 2: external MEIP remains asserted across software writes to MIP.
    // Writes of both zero and one must not clear or synthesize the hardware level.
    reset_n = 1'b0;
    ext_irq = 1'b1;
    initialize();
    imem[0] = enc_i(12'd0, 5'd0, 3'b000, 5'd1);         // x1 = 0
    imem[1] = enc_csr(12'h344, 5'd1, 3'b001, 5'd0);    // CSRRW x0,mip,x1
    imem[2] = enc_i(12'd1, 5'd0, 3'b000, 5'd2);        // x2 = 1
    imem[3] = enc_csr(12'h344, 5'd2, 3'b001, 5'd0);    // CSRRW x0,mip,x2
    imem[4] = enc_csr(12'h344, 5'd0, 3'b010, 5'd3);    // read MIP.MEIP
    imem[5] = enc_i(12'd9, 5'd0, 3'b000, 5'd4);        // sentinel
    repeat (2) @(negedge clk);
    reset_n = 1'b1;
    repeat (11) @(posedge clk);
    #1;
    if (dut.mcause !== 32'b0 || dut.x[4] !== 32'd9)
      $fatal(1, "FAIL: legal MIP writes trapped or stalled execution");
    if (dut.x[3] !== 32'h00000800)
      $fatal(1, "FAIL: software writes modified the read-only external MEIP indication; mip=%h", dut.x[3]);
    if (dut.ext_irq_sync !== 1'b1 || dmem_wstrb !== 4'b0)
      $fatal(1, "FAIL: external IRQ synchronization or memory side-effect isolation");
    $display("PASS: MIP writes are legal field-level no-ops and MEIP remains hardware-driven");
    $finish;
  end
endmodule
