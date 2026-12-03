`timescale 1ns/1ps
module tb_mandatory_machine_csrs;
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
    imem[64] = 32'h0000006f; // trap handler park loop

    // Install a known direct trap vector before probing mandatory machine CSRs.
    imem[0]  = enc_i(12'd256, 5'd0, 3'b000, 5'd31);
    imem[1]  = enc_csr(12'h305, 5'd31, 3'b001, 5'd0);
    imem[2]  = enc_csr(12'h301, 5'd0, 3'b010, 5'd1);  // read misa
    imem[3]  = enc_csr(12'hF11, 5'd0, 3'b010, 5'd2);  // read mvendorid
    imem[4]  = enc_csr(12'hF12, 5'd0, 3'b010, 5'd3);  // read marchid
    imem[5]  = enc_csr(12'hF13, 5'd0, 3'b010, 5'd4);  // read mimpid
    imem[6]  = enc_csr(12'hF14, 5'd0, 3'b010, 5'd5);  // read mhartid
    imem[7]  = enc_i(12'd1, 5'd0, 3'b000, 5'd6);       // nonzero MISA write data
    imem[8]  = enc_csr(12'h301, 5'd6, 3'b001, 5'd0);  // CSRRW misa: legal WARL write, ignored
    imem[9]  = enc_csr(12'h301, 5'd0, 3'b010, 5'd7);  // verify misa remains zero
    imem[10] = enc_csr(12'hF15, 5'd0, 3'b010, 5'd9);  // read mandatory mconfigptr
    imem[11] = enc_csr(12'hF14, 5'd0, 3'b001, 5'd0);  // illegal write to read-only mhartid

    repeat (2) @(negedge clk);
    reset_n = 1'b1;
    repeat (15) @(posedge clk);
    #1;
    if (dut.x[1] !== 32'b0 || dut.x[2] !== 32'b0 || dut.x[3] !== 32'b0 ||
        dut.x[4] !== 32'b0 || dut.x[5] !== 32'b0 || dut.x[7] !== 32'b0 || dut.x[9] !== 32'b0)
      $fatal(1, "FAIL: mandatory machine identification CSR reads must return zero in this implementation");
    if (dut.mcause !== 32'd2)
      $fatal(1, "FAIL: write attempt to read-only mhartid must raise illegal-instruction");
    if (dut.mepc !== 32'd44 || dut.mtval !== imem[11])
      $fatal(1, "FAIL: mandatory CSR write trap did not preserve mepc/mtval");
    if (pc_debug !== 32'h00000100)
      $fatal(1, "FAIL: mandatory CSR test did not enter mtvec");
    if (dut.x[0] !== 32'b0 || dmem_wstrb !== 4'b0)
      $fatal(1, "FAIL: mandatory CSR test violated x0 or emitted memory side effects");
    // Separate reset probe confirms that mconfigptr is read-only as well as readable.
    reset_n = 1'b0;
    ext_irq = 1'b0;
    for (i = 0; i < 128; i = i + 1) begin
      imem[i] = 32'h00000013;
      dmem[i] = 32'b0;
    end
    imem[64] = 32'h0000006f;
    imem[0] = enc_i(12'd256, 5'd0, 3'b000, 5'd31);
    imem[1] = enc_csr(12'h305, 5'd31, 3'b001, 5'd0);
    imem[2] = enc_i(12'd1, 5'd0, 3'b000, 5'd6);
    imem[3] = enc_csr(12'hF15, 5'd6, 3'b001, 5'd0); // attempt to write mconfigptr
    repeat (2) @(negedge clk);
    reset_n = 1'b1;
    repeat (8) @(posedge clk);
    #1;
    if (dut.mcause !== 32'd2 || dut.mepc !== 32'd12 || dut.mtval !== imem[3] ||
        pc_debug !== 32'h00000100)
      $fatal(1, "FAIL: mconfigptr must remain read-only and trap on write attempts");
    $display("PASS: mandatory machine ID reads, zero MISA WARL, read-only mhartid/mconfigptr, and mconfigptr=0");
    $finish;
  end
endmodule
