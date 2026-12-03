`timescale 1ns/1ps
module tb_zicsr_ops;
  logic imem_access_fault = 1'b0;
  logic dmem_access_fault = 1'b0;
  logic clk=0, reset_n=0, ext_irq=0;
  logic [31:0] imem_addr, imem_rdata, dmem_addr, dmem_wdata, dmem_rdata;
  logic [3:0] dmem_wstrb;
  logic trap_taken;
  logic [31:0] pc_debug, retire_count_debug;
  logic [31:0] imem [0:127];
  logic [31:0] dmem [0:127];
  integer p,i;

  rv32im_zicsr_singlecycle_core dut(.*);
  always #5 clk=~clk;
  always @* begin
    imem_rdata=imem[imem_addr[8:2]];
    dmem_rdata=dmem[dmem_addr[8:2]];
  end
  always @(posedge clk) begin
    if(reset_n)
      for(integer j=0;j<4;j=j+1)
        if(dmem_wstrb[j])
          dmem[dmem_addr[8:2]][8*j+:8] <= dmem_wdata[8*j+:8];
  end

  function automatic [31:0] enc_i(input [11:0] imm,input [4:0] rs1,
                                  input [2:0] f3,input [4:0] rd);
    enc_i={imm,rs1,f3,rd,7'b0010011};
  endfunction
  function automatic [31:0] enc_csr(input [11:0] csr,input [4:0] rs1_zimm,
                                    input [2:0] f3,input [4:0] rd);
    enc_csr={csr,rs1_zimm,f3,rd,7'b1110011};
  endfunction
  task automatic emit(input [31:0] instruction);
    begin imem[p]=instruction; p=p+1; end
  endtask
  task automatic ck(input bit ok,input [255:0] msg);
    if(!ok) begin $display("FAIL %0s pc=%h",msg,pc_debug); $fatal(1); end
  endtask

  initial begin
    p=0;
    for(i=0;i<128;i=i+1) begin imem[i]=32'h00000013; dmem[i]=0; end

    emit(enc_i(12'h055,5'd0,3'b000,5'd1));              // x1 = 0x55
    emit(enc_i(12'h00f,5'd0,3'b000,5'd2));              // x2 = 0x0f
    emit(enc_csr(12'h340,5'd1,3'b001,5'd4));             // CSRRW  x4,mscratch,x1
    emit(enc_csr(12'h340,5'd2,3'b010,5'd5));             // CSRRS  x5,mscratch,x2
    emit(enc_csr(12'h340,5'd2,3'b011,5'd6));             // CSRRC  x6,mscratch,x2
    emit(enc_csr(12'h340,5'd10,3'b101,5'd7));            // CSRRWI x7,mscratch,10
    emit(enc_csr(12'h340,5'd5,3'b110,5'd8));             // CSRRSI x8,mscratch,5
    emit(enc_csr(12'h340,5'd3,3'b111,5'd9));             // CSRRCI x9,mscratch,3
    emit(enc_csr(12'h340,5'd0,3'b010,5'd10));            // CSRRS rs1=x0: read, no write
    emit(enc_csr(12'h340,5'd0,3'b011,5'd11));            // CSRRC rs1=x0: read, no write
    emit(enc_csr(12'h340,5'd0,3'b110,5'd12));            // CSRRSI zimm=0: read, no write
    emit(enc_csr(12'h340,5'd0,3'b111,5'd13));            // CSRRCI zimm=0: read, no write
    emit(enc_csr(12'h340,5'd0,3'b001,5'd14));            // CSRRW rs1=x0 writes zero
    emit(enc_csr(12'h340,5'd0,3'b101,5'd15));            // CSRRWI zimm=0 writes zero
    emit(enc_csr(12'h340,5'd1,3'b001,5'd0));             // CSRRW rd=x0 still writes
    emit(enc_csr(12'h340,5'd2,3'b010,5'd0));             // CSRRS rd=x0 still sets
    emit(enc_csr(12'hC00,5'd0,3'b010,5'd16));            // CSRRS cycle,x0 is legal read-only access
    emit(enc_csr(12'hC00,5'd0,3'b110,5'd17));            // CSRRSI cycle,0 is legal read-only access

    #12 reset_n=1;
    repeat(p+2) @(posedge clk);
    #1;
    ck(dut.x[4]===32'h00000000,"CSRRW returns old CSR");
    ck(dut.x[5]===32'h00000055,"CSRRS returns old CSR");
    ck(dut.x[6]===32'h0000005f,"CSRRC returns old CSR");
    ck(dut.x[7]===32'h00000050,"CSRRWI returns old CSR");
    ck(dut.x[8]===32'h0000000a,"CSRRSI returns old CSR");
    ck(dut.x[9]===32'h0000000f,"CSRRCI returns old CSR");
    ck(dut.x[10]===32'h0000000c && dut.x[11]===32'h0000000c,
       "register-source zero suppresses CSRRS/CSRRC writes");
    ck(dut.x[12]===32'h0000000c && dut.x[13]===32'h0000000c,
       "immediate zero suppresses CSRRSI/CSRRCI writes");
    ck(dut.x[14]===32'h0000000c && dut.x[15]===32'h00000000,
       "CSRRW/CSRRWI zero source performs a write");
    ck(dut.mscratch===32'h0000005f,"rd=x0 does not suppress CSRRW/CSRRS CSR writes");
    ck(dut.x[16]!==32'bx && dut.x[17]!==32'bx,"read-only cycle CSR reads are defined");
    ck(dut.mcause===32'd0 && trap_taken===1'b0,"valid CSR operations do not trap");
    ck(dut.x[0]===32'd0,"x0 remains hardwired zero");
    $display("PASS: all six Zicsr operations, zero-source suppression, rd=x0, and read-only CSR reads");
    $finish;
  end
endmodule
