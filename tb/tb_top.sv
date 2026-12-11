`timescale 1ns/1ps
module tb_top;
  logic imem_access_fault = 1'b0;
  logic dmem_access_fault = 1'b0;
 logic clk=0,reset_n=0,ext_irq=0;
 logic [31:0] imem_addr,imem_rdata,dmem_addr,dmem_wdata,dmem_rdata,pc_debug,retire_count_debug;
 logic [3:0] dmem_wstrb; logic trap_taken;
 logic [31:0] imem[0:127],dmem[0:127];
 integer i,j,cycles;

 rv32im_zicsr_singlecycle_core dut(.*);
 rv32_retirement_trace_monitor u_retirement_trace(
  .clk(clk), .reset_n(reset_n),
  .pc(dut.pc), .instruction(dut.insn), .next_pc(dut.npc),
  .rd(dut.rd), .reg_write_intent(dut.regwe), .rd_value(dut.rdval),
  .trap(dut.exc), .trap_cause(dut.trap_cause), .trap_value(dut.trap_value),
  .effective_address(dut.ea), .memory_address(dmem_addr),
  .memory_read_data(dmem_rdata), .memory_write_data(dmem_wdata),
  .memory_write_strobes(dmem_wstrb), .csr_write(dut.csrwe),
  .csr_address(dut.ca), .csr_old_value(dut.csr_old), .csr_new_value(dut.csr_new),
  .mstatus(dut.mstatus), .mepc(dut.mepc), .mcause(dut.mcause), .mtval(dut.mtval),
  .retired_count(retire_count_debug), .x0_is_zero(dut.x[0] == 32'b0)
 );
 always #5 clk=~clk;
 always @* begin imem_rdata=imem[imem_addr[8:2]];dmem_rdata=dmem[dmem_addr[8:2]];end
 always @(posedge clk) if(reset_n) for(j=0;j<4;j=j+1) if(dmem_wstrb[j]) dmem[dmem_addr[8:2]][8*j+:8]<=dmem_wdata[8*j+:8];
 function automatic [31:0] R(input [6:0] f7,input [4:0] r2,input [4:0] r1,input [2:0] f3,input [4:0] rd);
  R={f7,r2,r1,f3,rd,7'b0110011};
 endfunction
 function automatic [31:0] I(input integer v,input [4:0] r1,input [2:0] f3,input [4:0] rd,input [6:0] op);
  I={v[11:0],r1,f3,rd,op};
 endfunction
 function automatic [31:0] S(input integer v,input [4:0] r2,input [4:0] r1,input [2:0] f3);
  S={v[11:5],r2,r1,f3,v[4:0],7'b0100011};
 endfunction
 function automatic [31:0] B(input integer v,input [4:0] r2,input [4:0] r1,input [2:0] f3);
  B={v[12],v[10:5],r2,r1,f3,v[4:1],v[11],7'b1100011};
 endfunction
 task automatic ck(input bit ok,input [255:0] label);
  if(!ok)begin $display("FAIL %0s pc=%h",label,pc_debug);$fatal(1);end
 endtask
 initial begin
    $dumpfile("build/core_smoke.vcd");
    $dumpvars(0, tb_top);
  for(i=0;i<128;i=i+1)begin imem[i]=32'h00000013;dmem[i]=0;end
  imem[0]=I(10,0,0,1,7'b0010011);       // ADDI x1,10
  imem[1]=I(3,0,0,2,7'b0010011);        // ADDI x2,3
  imem[2]=R(0,2,1,0,3);                 // ADD x3,13
  imem[3]=R(7'b0100000,2,1,0,4);        // SUB x4,7
  imem[4]=R(0,2,1,1,5);                 // SLL x5,80
  imem[5]=R(0,1,2,2,6);                 // SLT x6,1
  imem[6]=R(0,1,2,3,7);                 // SLTU x7,1
  imem[7]=R(0,2,1,4,8);                 // XOR x8,9
  imem[8]=R(0,2,1,5,9);                 // SRL x9,1
  imem[9]=R(0,2,1,6,10);                // OR x10,11
  imem[10]=R(0,2,1,7,11);               // AND x11,2
  imem[11]=I(-1,1,4,12,7'b0010011);     // XORI
  imem[12]=I(5,1,6,13,7'b0010011);      // ORI
  imem[13]=I(7,1,7,14,7'b0010011);      // ANDI
  imem[14]={7'b0100000,5'd1,5'd1,3'b101,5'd15,7'b0010011}; // SRAI
  imem[15]=R(1,2,1,0,16);               // MUL
  imem[16]=R(1,2,1,1,17);               // MULH
  imem[17]=R(1,2,1,2,18);               // MULHSU
  imem[18]=R(1,2,1,3,19);               // MULHU
  imem[19]=R(1,2,1,4,20);               // DIV
  imem[20]=R(1,2,1,5,21);               // DIVU
  imem[21]=R(1,2,1,6,22);               // REM
  imem[22]=R(1,2,1,7,23);               // REMU
  imem[23]=I(64,0,0,24,7'b0010011);     // base address
  imem[24]=S(0,1,24,2);                 // SW
  imem[25]=I(0,24,2,25,7'b0000011);     // LW
  imem[26]=S(1,2,24,0);                 // SB
  imem[27]=I(1,24,4,26,7'b0000011);     // LBU
  imem[28]=S(2,2,24,1);                 // SH
  imem[29]=I(2,24,5,27,7'b0000011);     // LHU
  imem[30]=B(8,1,1,0);                  // BEQ taken, skip instruction 31
  imem[31]=I(99,0,0,28,7'b0010011);
  imem[32]=I(7,0,0,28,7'b0010011);
  imem[33]={20'h12345,5'd29,7'b0110111}; // LUI
  imem[34]={20'h00001,5'd30,7'b0010111}; // AUIPC
  imem[35]={20'h00002,5'd24,7'b0110111}; // LUI x24,0x2 -> 0x2000
  imem[36]=I(32'h00000800,24,3'b000,24,7'b0010011); // ADDI x24,x24,-2048 -> 0x1800
  imem[37]=I(32'h00000300,24,3'b001,0,7'b1110011); // CSRRW x0,mstatus,x24
  imem[38]=I(32'h00000300,0,3'b010,31,7'b1110011); // CSRRS x31,mstatus,x0
  imem[39]=I(32'h00000340,1,3'b001,0,7'b1110011); // CSRRW mscratch,x1
  imem[40]=I(32'h00000340,0,3'b010,2,7'b1110011); // CSRRS x2,mscratch,x0
  imem[41]=I(32'h00000340,2,3'b011,3,7'b1110011); // CSRRC x3,mscratch,x2
  imem[42]=I(32'h00000340,5,3'b101,4,7'b1110011); // CSRRWI x4,mscratch,5
  imem[43]=I(32'h00000340,2,3'b110,5,7'b1110011); // CSRRSI x5,mscratch,2
  imem[44]=I(32'h00000340,1,3'b111,6,7'b1110011); // CSRRCI x6,mscratch,1
  #12 reset_n=1;
  repeat(35) @(posedge clk);
  #1;
  ck(dut.x[3]==13,"ADD");ck(dut.x[4]==7,"SUB");ck(dut.x[5]==80,"SLL");
  ck(dut.x[6]==1,"SLT");ck(dut.x[7]==1,"SLTU");ck(dut.x[8]==9,"XOR");
  ck(dut.x[9]==1,"SRL");ck(dut.x[10]==11,"OR");ck(dut.x[11]==2,"AND");
  ck(dut.x[12]==32'hfffffff5,"XORI");ck(dut.x[13]==15,"ORI");ck(dut.x[14]==2,"ANDI");ck(dut.x[15]==5,"SRAI");
  ck(dut.x[16]==30,"MUL");ck(dut.x[17]==0,"MULH");ck(dut.x[18]==0,"MULHSU");ck(dut.x[19]==0,"MULHU");
  ck(dut.x[20]==3,"DIV");ck(dut.x[21]==3,"DIVU");ck(dut.x[22]==1,"REM");ck(dut.x[23]==1,"REMU");
  ck(dut.x[25]==10,"LW");ck(dut.x[26]==3,"LBU");ck(dut.x[27]==3,"LHU");ck(dut.x[28]==7,"BEQ");
  ck(dut.x[29]==32'h12345000,"LUI");ck(dut.x[30]==32'h00001088,"AUIPC");
  repeat(10) @(posedge clk);
  #1;
  ck(dut.x[31]==32'h00001800,"CSR read / machine-only MPP");
  ck(dut.x[2]==10,"CSRRW/CSRRS readback");ck(dut.x[3]==10,"CSRRC old value");
  ck(dut.x[4]==0,"CSRRWI old value");ck(dut.x[5]==5,"CSRRSI old value");
  ck(dut.x[6]==7,"CSRRCI old value");ck(dut.mscratch==6,"CSR writeback sequence");
  $display("PASS: RV32IM/Zicsr directed smoke test; retired=%0d",retire_count_debug);$finish;
 end
endmodule
