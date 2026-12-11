`timescale 1ns/1ps
module rv32im_zicsr_singlecycle_core #(
 parameter logic [31:0] RESET_PC = 32'h00000000
)(
 input logic clk,reset_n,input logic ext_irq,
 output logic [31:0] imem_addr,input logic [31:0] imem_rdata,input logic imem_access_fault,
 output logic [31:0] dmem_addr,output logic [31:0] dmem_wdata,output logic [3:0] dmem_wstrb,input logic [31:0] dmem_rdata,input logic dmem_access_fault,
 output logic trap_taken,output logic [31:0] pc_debug,output logic [31:0] retire_count_debug
);
 logic [31:0] pc,x[0:31],mstatus,mie,mtvec,mscratch,mepc,mcause,mtval;
 (* ASYNC_REG = "TRUE", altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *) logic ext_irq_meta,ext_irq_sync;
 logic [63:0] mcycle,minstret;
 logic [31:0] insn,a,b,imm,rdval,npc,ea,mem_ea,csr_old,csr_new,trap_target,trap_cause,trap_value;
 logic [63:0] booth_product;
 logic booth_signed_a,booth_signed_b;
 logic [4:0] rs1,rs2,rd,shamt; logic [6:0] op,f7; logic [2:0] f3;
 logic regwe,csrwe,illegal,exc,branch,irq,wr_intent; logic [11:0] ca;
 logic [3:0] strobe; logic [7:0] lane;
 integer i;
 assign imem_addr=pc; assign pc_debug=pc; assign retire_count_debug=minstret[31:0];
 // Keep instruction decode and multiplier operands outside the main combinational
 // decode process. This makes the Booth input cone visibly acyclic to lint tools.
 assign insn=imem_rdata;
 assign op=insn[6:0]; assign f3=insn[14:12]; assign f7=insn[31:25];
 assign rd=insn[11:7]; assign rs1=insn[19:15]; assign rs2=insn[24:20];
 assign shamt=insn[24:20];
 assign a=(rs1==0)?32'b0:x[rs1];
 assign b=(rs2==0)?32'b0:x[rs2];
 assign irq=reset_n && ext_irq_sync && mstatus[3] && mie[11];
 assign booth_signed_a=(f3==3'b001)||(f3==3'b010);
 assign booth_signed_b=(f3==3'b001);
 rv32m_booth_radix4 u_booth_mul(.a(a),.b(b),.signed_a(booth_signed_a),.signed_b(booth_signed_b),.product(booth_product));

 function automatic [31:0] csr_read(input logic [11:0] c);
  case(c)
   12'h301:csr_read=32'b0; // misa is unimplemented; zero requires non-standard capability discovery.
   12'hF11:csr_read=32'b0;12'hF12:csr_read=32'b0;12'hF13:csr_read=32'b0;12'hF14:csr_read=32'b0;12'hF15:csr_read=32'b0; // mconfigptr: no platform configuration structure is published.
   12'h300:csr_read=mstatus;12'h304:csr_read=mie;12'h305:csr_read=mtvec;12'h340:csr_read=mscratch;
   12'h341:csr_read=mepc;12'h342:csr_read=mcause;12'h343:csr_read=mtval;12'h344:csr_read={20'b0,ext_irq_sync,11'b0};
   12'hB00:csr_read=mcycle[31:0];12'hB80:csr_read=mcycle[63:32];12'hB02:csr_read=minstret[31:0];12'hB82:csr_read=minstret[63:32];
   12'hC00:csr_read=mcycle[31:0];12'hC80:csr_read=mcycle[63:32];12'hC02:csr_read=minstret[31:0];12'hC82:csr_read=minstret[63:32];
   default:csr_read=0;
  endcase
 endfunction
 // Generate the memory address independently of returned load data.
 // This keeps the address path acyclic and avoids a process-level feedback
 // warning through the combined load decode process.
 always @* begin
  mem_ea=0;
  case(op)
   7'b0000011: mem_ea=a+{{20{insn[31]}},insn[31:20]};
   7'b0100011: mem_ea=a+{{20{insn[31]}},insn[31:25],insn[11:7]};
   default: mem_ea=0;
  endcase
  dmem_addr={mem_ea[31:2],2'b00};
 end

 always @* begin
  imm=0;rdval=0;npc=pc+4;ea=0;
  regwe=0;csrwe=0;illegal=0;exc=0;branch=0;wr_intent=0;ca=insn[31:20];csr_old=csr_read(ca);csr_new=0;
  trap_cause=0;trap_value=0;trap_target={mtvec[31:2],2'b00};dmem_wdata=0;dmem_wstrb=0;strobe=0;lane=0;
  if(pc[1:0]!=0) begin exc=1;trap_cause=0;trap_value=pc;end
  // Project policy: a coincident instruction-fetch access fault wins over accepted MEI. This cross-class tie-break is tested in tb_trap_csr.sv.
  else if(imem_access_fault) begin exc=1;trap_cause=32'd1;trap_value=pc;end
  else case(op)
   7'b0110011:begin
    regwe=1;
    if(f7==1) case(f3)
     // The shared Booth unit computes all four RV32M multiply variants.
     // MUL consumes the low word; the high-word variants select product[63:32].
     0:rdval=booth_product[31:0];
     1:rdval=booth_product[63:32];
     2:rdval=booth_product[63:32];
     3:rdval=booth_product[63:32];
     4:if(b==0)rdval=32'hffffffff;else if(a==32'h80000000&&b==32'hffffffff)rdval=a;else rdval=$signed(a)/$signed(b);
     5:rdval=(b==0)?32'hffffffff:a/b;
     6:if(b==0)rdval=a;else if(a==32'h80000000&&b==32'hffffffff)rdval=0;else rdval=$signed(a)%$signed(b);
     7:rdval=(b==0)?a:a%b;
    endcase
    else case({f7,f3})
     {7'b0,3'b000}:rdval=a+b;{7'b0100000,3'b000}:rdval=a-b;{7'b0,3'b001}:rdval=a<<b[4:0];
     {7'b0,3'b010}:rdval=($signed(a)<$signed(b))?32'd1:32'd0;{7'b0,3'b011}:rdval=(a<b)?32'd1:32'd0;{7'b0,3'b100}:rdval=a^b;
     {7'b0,3'b101}:rdval=a>>b[4:0];{7'b0100000,3'b101}:rdval=$signed(a)>>>b[4:0];
     {7'b0,3'b110}:rdval=a|b;{7'b0,3'b111}:rdval=a&b;default:illegal=1;
    endcase
   end
   7'b0010011:begin regwe=1;imm={{20{insn[31]}},insn[31:20]};case(f3)
    0:rdval=a+imm;2:rdval=($signed(a)<$signed(imm))?32'd1:32'd0;3:rdval=(a<imm)?32'd1:32'd0;4:rdval=a^imm;6:rdval=a|imm;7:rdval=a&imm;
    1:if(f7==0)rdval=a<<shamt;else illegal=1;
    5:if(f7==0)rdval=a>>shamt;else if(f7==7'b0100000)rdval=$signed(a)>>>shamt;else illegal=1;
    default:illegal=1;
   endcase end
   7'b0000011:begin
    imm={{20{insn[31]}},insn[31:20]};ea=mem_ea;lane=dmem_rdata[(ea[1:0]*8)+:8];regwe=1;
    case(f3)
     0:rdval={{24{lane[7]}},lane};4:rdval={24'b0,lane};
     1:if(ea[0])begin exc=1;trap_cause=4;trap_value=ea;end else rdval=ea[1]?{{16{dmem_rdata[31]}},dmem_rdata[31:16]}:{{16{dmem_rdata[15]}},dmem_rdata[15:0]};
     5:if(ea[0])begin exc=1;trap_cause=4;trap_value=ea;end else rdval=ea[1]?{16'b0,dmem_rdata[31:16]}:{16'b0,dmem_rdata[15:0]};
     2:if(ea[1:0]!=0)begin exc=1;trap_cause=4;trap_value=ea;end else rdval=dmem_rdata;
     default:illegal=1;
    endcase
   end
   7'b0100011:begin
    imm={{20{insn[31]}},insn[31:25],insn[11:7]};ea=mem_ea;
    case(f3)
     0:begin strobe=4'b0001<<ea[1:0];dmem_wdata=b<<(ea[1:0]*8);end
     1:if(ea[0])begin exc=1;trap_cause=6;trap_value=ea;end else begin strobe=ea[1]?4'b1100:4'b0011;dmem_wdata=b<<(ea[1]*16);end
     2:if(ea[1:0]!=0)begin exc=1;trap_cause=6;trap_value=ea;end else begin strobe=4'b1111;dmem_wdata=b;end
     default:illegal=1;
    endcase dmem_wstrb=strobe;
   end
   7'b1100011:begin
    imm={{19{insn[31]}},insn[31],insn[7],insn[30:25],insn[11:8],1'b0};
    case(f3)0:branch=(a==b);1:branch=(a!=b);4:branch=($signed(a)<$signed(b));5:branch=($signed(a)>=$signed(b));6:branch=(a<b);7:branch=(a>=b);default:illegal=1;endcase
    if(branch)begin npc=pc+imm;if(npc[1:0]!=0)begin exc=1;trap_cause=0;trap_value=npc;end end
   end
   7'b1101111:begin imm={{11{insn[31]}},insn[31],insn[19:12],insn[20],insn[30:21],1'b0};regwe=1;rdval=pc+4;npc=pc+imm;if(npc[1:0]!=0)begin exc=1;trap_cause=0;trap_value=npc;end end
   7'b1100111:begin imm={{20{insn[31]}},insn[31:20]};regwe=1;rdval=pc+4;npc=(a+imm)&32'hfffffffe;if(f3!=0)illegal=1;else if(npc[1:0]!=0)begin exc=1;trap_cause=0;trap_value=npc;end end
   7'b0110111:begin regwe=1;rdval={insn[31:12],12'b0};end
   7'b0010111:begin regwe=1;rdval=pc+{insn[31:12],12'b0};end
   7'b0001111:begin
    // Base RV32I FENCE: conservative global ordering for this in-order,
    // single-cycle, uncached platform. RAM/MMIO accesses commit at the
    // instruction edge; there is no cache, store buffer, outstanding bus
    // request, or reorder queue. Base implementations ignore rs1/rd and
    // treat reserved fm/pred/succ combinations as a normal FENCE.
    // FENCE.I is Zifencei and remains illegal in this project profile.
    if(f3==3'b000) begin regwe=0;csrwe=0;dmem_wstrb=0;end
    else illegal=1;
   end
   7'b1110011:begin
    if(insn==32'h00000073)begin exc=1;trap_cause=11;end
    else if(insn==32'h00100073)begin exc=1;trap_cause=3;trap_value=pc;end
    else if(insn==32'h30200073)npc=mepc;
    else if(f3!=0)begin
     if(!((ca==12'h300)||(ca==12'h301)||(ca==12'h304)||(ca==12'h305)||(ca==12'h340)||(ca==12'h341)||(ca==12'h342)||(ca==12'h343)||(ca==12'h344)||(ca==12'hB00)||(ca==12'hB80)||(ca==12'hB02)||(ca==12'hB82)||(ca==12'hC00)||(ca==12'hC80)||(ca==12'hC02)||(ca==12'hC82)||(ca==12'hF11)||(ca==12'hF12)||(ca==12'hF13)||(ca==12'hF14)||(ca==12'hF15)))illegal=1;
     case(f3[1:0])
      1:begin csr_new=f3[2]?{27'b0,rs1}:a;wr_intent=1;end
      2:begin csr_new=csr_old|(f3[2]?{27'b0,rs1}:a);wr_intent=(rs1!=0);end
      3:begin csr_new=csr_old&~(f3[2]?{27'b0,rs1}:a);wr_intent=(rs1!=0);end
      default:illegal=1;
     endcase
     if(ca[11:10]==2'b11)if(wr_intent)illegal=1;
     regwe=1;rdval=csr_old;csrwe=wr_intent;
    end else illegal=1;
   end
   default:illegal=1;
  endcase
  if(illegal)begin exc=1;trap_cause=2;trap_value=insn;end
  else if(!exc && dmem_access_fault && ((op==7'b0000011)||(op==7'b0100011))) begin
   exc=1;
   trap_cause=(op==7'b0000011)?32'd5:32'd7;
   trap_value=ea;
  end
  // Synchronous exceptions from the current instruction take priority over
  // a pending machine-external interrupt. Only take MEI after decode proves
  // that the instruction itself has no exception (including misalignment and
  // data access faults); all architectural side effects are then suppressed.
  else if(!exc && irq) begin
   exc=1;
   trap_cause=32'h8000000B;
   trap_value=0;
  end
  if(exc)begin regwe=0;csrwe=0;dmem_wstrb=0;trap_target={mtvec[31:2],2'b00};if(mtvec[1:0]==1&&trap_cause[31])trap_target={mtvec[31:2],2'b00}+{trap_cause[29:0],2'b00};npc=trap_target;end
  // Suppress debug trap indication while asynchronous reset is asserted.
  trap_taken=reset_n && exc;
 end
 always_ff @(posedge clk or negedge reset_n)begin
  if(!reset_n)begin ext_irq_meta<=0;ext_irq_sync<=0;pc<=RESET_PC;mstatus<=32'h00001800;mie<=0;mtvec<=0;mscratch<=0;mepc<=0;mcause<=0;mtval<=0;mcycle<=0;minstret<=0;for(i=0;i<32;i=i+1)x[i]<=0;end
  else begin
   ext_irq_meta<=ext_irq;ext_irq_sync<=ext_irq_meta;
   // Explicit M-mode counter writes take priority over the autonomous cycle increment.
   if(!exc && csrwe && (ca==12'hB00)) mcycle<={mcycle[63:32],csr_new};
   else if(!exc && csrwe && (ca==12'hB80)) mcycle<={csr_new,mcycle[31:0]};
   else mcycle<=mcycle+1;
   if(exc)begin mepc<=pc;mcause<=trap_cause;mtval<=trap_value;mstatus[7]<=mstatus[3];mstatus[3]<=0;mstatus[12:11]<=2'b11;pc<=npc;end
   else begin
    pc<=npc;if(regwe&&rd!=0)x[rd]<=rdval;
    if(csrwe)case(ca)
     12'h300:mstatus<=(csr_new&32'h00000888)|32'h00001800;12'h304:mie<=csr_new&32'h00000800;
     12'h301:; // misa is unimplemented; writes leave the required zero readback unchanged.
     12'h344:; // MIP writes are legal but read-only fields, including MEIP, ignore software writes.
     12'h305:mtvec<={csr_new[31:2],(csr_new[1:0]==1)?2'b01:2'b00};
     12'h340:mscratch<=csr_new;12'h341:mepc<={csr_new[31:2],2'b00};12'h342:mcause<=csr_new;12'h343:mtval<=csr_new;default:;
    endcase
    if(insn==32'h30200073)begin mstatus[3]<=mstatus[7];mstatus[7]<=1;mstatus[12:11]<=2'b11;end
    // Explicit writes take priority over the automatic retirement increment.
    if(!exc && csrwe && (ca==12'hB02)) minstret<={minstret[63:32],csr_new};
    else if(!exc && csrwe && (ca==12'hB82)) minstret<={csr_new,minstret[31:0]};
    else if(!exc) minstret<=minstret+1;
   end
   x[0]<=0;
  end
 end
endmodule
