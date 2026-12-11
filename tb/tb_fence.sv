`timescale 1ns/1ps
module tb_fence;
  logic clk=0, reset_n=0, ext_irq=0;
  logic imem_access_fault=0, dmem_access_fault=0;
  logic [31:0] imem_addr, imem_rdata, dmem_addr, dmem_wdata, dmem_rdata;
  logic [3:0] dmem_wstrb;
  logic trap_taken;
  logic [31:0] pc_debug, retire_count_debug;
  logic [31:0] imem[0:31], dmem[0:31];
  integer i, fence_count=0, trap_count=0;
  rv32im_zicsr_singlecycle_core dut(.*);
  always #5 clk=~clk;
  always @* begin
    imem_rdata=imem[imem_addr[6:2]];
    dmem_rdata=dmem[dmem_addr[6:2]];
  end
  always @(posedge clk) begin
    if(reset_n) begin
      for(integer k=0;k<4;k=k+1)
        if(dmem_wstrb[k]) dmem[dmem_addr[6:2]][8*k +: 8] <= dmem_wdata[8*k +: 8];
      if(trap_taken) trap_count=trap_count+1;
      if(imem_rdata[6:0]==7'b0001111 && imem_rdata[14:12]==3'b000) begin
        if(trap_taken || dmem_wstrb!==4'b0000 || dut.regwe || dut.csrwe)
          $fatal(1,"Legal FENCE trapped or produced an architectural side effect at PC=%08h",pc_debug);
        if(dut.npc!==pc_debug+32'd4)
          $fatal(1,"FENCE failed to retire sequentially at PC=%08h",pc_debug);
        fence_count=fence_count+1;
      end
    end
  end
  function automatic [31:0] enc_i(input logic [11:0] imm,input logic [4:0] rs1,input logic [2:0] f3,input logic [4:0] rd,input logic [6:0] op);
    enc_i={imm,rs1,f3,rd,op};
  endfunction
  function automatic [31:0] enc_s(input logic [11:0] imm,input logic [4:0] rs2,input logic [4:0] rs1,input logic [2:0] f3);
    enc_s={imm[11:5],rs2,rs1,f3,imm[4:0],7'b0100011};
  endfunction
  function automatic [31:0] enc_csr(input logic [11:0] csr,input logic [4:0] rs1,input logic [2:0] f3,input logic [4:0] rd);
    enc_csr={csr,rs1,f3,rd,7'b1110011};
  endfunction
  function automatic [31:0] enc_fence(input logic [3:0] fm,input logic [3:0] pred,input logic [3:0] succ,input logic [4:0] rs1,input logic [4:0] rd);
    enc_fence={fm,pred,succ,rs1,3'b000,rd,7'b0001111};
  endfunction
  initial begin
    $dumpfile("build/fence.vcd"); $dumpvars(0,tb_fence);
    for(i=0;i<32;i=i+1) begin imem[i]=32'h00000013; dmem[i]=0; end
    imem[0]=enc_i(12'd42,0,3'b000,5'd1,7'b0010011); // ADDI x1,42
    imem[1]=enc_s(12'd0,5'd1,0,3'b010); // SW x1,0(x0)
    imem[2]=enc_fence(4'b0000,4'b0011,4'b0011,0,0); // FENCE RW,RW
    imem[3]=enc_i(0,0,3'b010,5'd2,7'b0000011); // LW x2,0(x0)
    imem[4]=enc_fence(4'b1000,4'b0011,4'b0011,0,0); // FENCE.TSO
    imem[5]=enc_i(12'd7,0,3'b000,5'd3,7'b0010011); // ADDI x3,7
    imem[6]=enc_fence(4'b0101,4'b1111,4'b1111,5'd4,5'd5); // reserved fm and nonzero rs1/rd
    imem[7]=enc_fence(4'b0000,4'b0000,4'b0000,5'd6,5'd7); // empty sets; ignored rs1/rd
    imem[8]=enc_i(12'd64,0,3'b000,5'd4,7'b0010011); // mtvec=0x40
    imem[9]=enc_csr(12'h305,5'd4,3'b001,0); // CSRRW x0,mtvec,x4
    imem[10]=32'h0000100f; // FENCE.I is outside base RV32I and unsupported here
    imem[16]=enc_i(12'd9,0,3'b000,5'd6,7'b0010011); // trap handler
    imem[17]=32'h0000006f; // JAL x0,0
    repeat(3) @(posedge clk); #1 reset_n=1;
    repeat(40) @(posedge clk); #1;
    if(dut.x[1]!==32'd42 || dmem[0]!==32'd42 || dut.x[2]!==32'd42)
      $fatal(1,"SW/FENCE/LW ordering observation failed");
    if(dut.x[3]!==32'd7 || dut.x[6]!==32'd9)
      $fatal(1,"Execution did not continue after FENCE/FENCE.I trap");
    if(fence_count!==4) $fatal(1,"Expected four legal FENCE encodings, observed %0d",fence_count);
    if(trap_count!==1 || dut.mcause!==32'd2 || dut.mepc!==32'd40 || dut.mtval!==32'h0000100f)
      $fatal(1,"FENCE.I illegal-instruction trap mismatch: traps=%0d cause=%08h mepc=%08h mtval=%08h",trap_count,dut.mcause,dut.mepc,dut.mtval);
    if(dut.pc!==32'd68) $fatal(1,"Trap handler terminal loop not reached: PC=%08h",dut.pc);
    $display("PASS FENCE: global ordering point, FENCE.TSO, reserved encodings, ignored rs1/rd, no side effects, and FENCE.I illegal without Zifencei");
    $finish;
  end
  initial begin #100_000; $fatal(1,"FENCE testbench global timeout"); end
endmodule
