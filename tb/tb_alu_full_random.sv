`timescale 1ns/1ps
// Full-core RV32I ALU differential stress.
// 10,000 vectors for each of ten R-type and nine I-type ALU operations.
module tb_alu_full_random;
  logic imem_access_fault=0, dmem_access_fault=0;
  logic clk=0, reset_n=0, ext_irq=0;
  logic [31:0] imem_addr,imem_rdata,dmem_addr,dmem_wdata,dmem_rdata;
  logic [3:0] dmem_wstrb;
  logic trap_taken;
  logic [31:0] pc_debug,retire_count_debug;
  logic [31:0] imem[0:262143];
  logic [31:0] expected[0:189999], expected_pc[0:189999];
  logic [31:0] a_val,b_val,exp_val,rng_state;
  logic [11:0] imm12;
  logic [6:0] funct7;
  logic [2:0] funct3;
  integer p,i,pair_index,op_index,expected_count,expected_seen;

  rv32im_zicsr_singlecycle_core dut(.*);
  always #5 clk=~clk;
  always_comb begin
    imem_rdata=imem[imem_addr[18:2]];
    dmem_rdata=32'b0;
  end

  function automatic [31:0] xorshift32(input [31:0] value);
    reg [31:0] x;
    begin x=value; x=x^(x<<13); x=x^(x>>17); x=x^(x<<5); xorshift32=x; end
  endfunction
  function automatic [31:0] enc_i(input [11:0] imm,input [4:0] rs1,input [2:0] f3,input [4:0] rd);
    enc_i={imm,rs1,f3,rd,7'b0010011};
  endfunction
  function automatic [31:0] enc_r(input [6:0] f7,input [4:0] rs2,input [4:0] rs1,input [2:0] f3,input [4:0] rd);
    enc_r={f7,rs2,rs1,f3,rd,7'b0110011};
  endfunction
  task automatic emit(input [31:0] instruction);
    begin imem[p]=instruction; p=p+1; end
  endtask
  task automatic emit_li(input [4:0] rd,input [31:0] value);
    reg [19:0] upper; reg [11:0] lower;
    begin
      upper=(value+32'h00000800)>>12; lower=value[11:0];
      emit({upper,rd,7'b0110111});
      emit({lower,rd,3'b000,rd,7'b0010011});
    end
  endtask
  task automatic record_expected(input [31:0] value);
    begin expected[expected_count]=value; expected_pc[expected_count]=p*4; expected_count=expected_count+1; end
  endtask

  // Compare the combinational result on the instruction immediately before
  // its rising-edge architectural commit.
  always @(posedge clk) begin
    if(reset_n) begin
      if(dut.exc) $fatal(1,"Unexpected ALU trap PC=%08x insn=%08x",pc_debug,dut.insn);
      if(expected_seen<expected_count && pc_debug==expected_pc[expected_seen]) begin
        if(dut.regwe!==1'b1 || dut.rd!==5'd3 || dut.rdval!==expected[expected_seen])
          $fatal(1,"ALU mismatch #%0d PC=%08x insn=%08x got=%08x expected=%08x",
                 expected_seen,pc_debug,dut.insn,dut.rdval,expected[expected_seen]);
        expected_seen=expected_seen+1;
      end
    end
  end

  initial begin
    p=0; expected_count=0; expected_seen=0; rng_state=32'hBB67AE85;
    for(pair_index=0;pair_index<10000;pair_index=pair_index+1) begin
      case(pair_index)
        0:begin a_val=32'h00000000;b_val=32'h00000000;end
        1:begin a_val=32'hFFFFFFFF;b_val=32'h00000001;end
        2:begin a_val=32'h80000000;b_val=32'h00000001;end
        3:begin a_val=32'h7FFFFFFF;b_val=32'hFFFFFFFF;end
        4:begin a_val=32'h80000000;b_val=32'hFFFFFFFF;end
        5:begin a_val=32'h00000001;b_val=32'h0000001F;end
        6:begin a_val=32'hFFFFFFFF;b_val=32'h00000020;end
        7:begin a_val=32'h55555555;b_val=32'hAAAAAAAA;end
        8:begin a_val=32'h12345678;b_val=32'h87654321;end
        9:begin a_val=32'hDEADBEEF;b_val=32'h00000003;end
        10:begin a_val=32'h00000000;b_val=32'hFFFFFFFF;end
        11:begin a_val=32'hFFFFFFFF;b_val=32'hFFFFFFFF;end
        12:begin a_val=32'h80000001;b_val=32'h0000001F;end
        13:begin a_val=32'h7FFFFFFF;b_val=32'h0000001F;end
        14:begin a_val=32'h00000001;b_val=32'h00000000;end
        15:begin a_val=32'h80000000;b_val=32'h00000000;end
        default:begin rng_state=xorshift32(rng_state);a_val=rng_state;rng_state=xorshift32(rng_state);b_val=rng_state;end
      endcase
      emit_li(5'd1,a_val); emit_li(5'd2,b_val);

      // Ten R-type operations.
      for(op_index=0;op_index<10;op_index=op_index+1) begin
        funct7=7'b0;
        case(op_index)
          0:begin funct3=0;exp_val=a_val+b_val;end
          1:begin funct7=7'b0100000;funct3=0;exp_val=a_val-b_val;end
          2:begin funct3=1;exp_val=a_val<<b_val[4:0];end
          3:begin funct3=2;exp_val=($signed(a_val)<$signed(b_val))?1:0;end
          4:begin funct3=3;exp_val=(a_val<b_val)?1:0;end
          5:begin funct3=4;exp_val=a_val^b_val;end
          6:begin funct3=5;exp_val=a_val>>b_val[4:0];end
          7:begin funct7=7'b0100000;funct3=5;exp_val=$signed(a_val)>>>b_val[4:0];end
          8:begin funct3=6;exp_val=a_val|b_val;end
          default:begin funct3=7;exp_val=a_val&b_val;end
        endcase
        record_expected(exp_val); emit(enc_r(funct7,5'd2,5'd1,funct3,5'd3));
      end

      // Nine I-type operations; immediate stream is independently seeded.
      for(op_index=0;op_index<9;op_index=op_index+1) begin
        rng_state=xorshift32(rng_state); imm12=rng_state[11:0]; funct7=7'b0;
        case(op_index)
          0:begin funct3=0;exp_val=a_val+{{20{imm12[11]}},imm12};end
          1:begin funct3=2;exp_val=($signed(a_val)<$signed({{20{imm12[11]}},imm12}))?1:0;end
          2:begin funct3=3;exp_val=(a_val<{{20{imm12[11]}},imm12})?1:0;end
          3:begin funct3=4;exp_val=a_val^{{20{imm12[11]}},imm12};end
          4:begin funct3=6;exp_val=a_val|{{20{imm12[11]}},imm12};end
          5:begin funct3=7;exp_val=a_val&{{20{imm12[11]}},imm12};end
          6:begin funct3=1;exp_val=a_val<<imm12[4:0];end
          7:begin funct3=5;exp_val=a_val>>imm12[4:0];end
          default:begin funct7=7'b0100000;funct3=5;exp_val=$signed(a_val)>>>imm12[4:0];end
        endcase
        record_expected(exp_val);
        if(op_index>=6) emit(enc_i({funct7,imm12[4:0]},5'd1,funct3,5'd3));
        else emit(enc_i(imm12,5'd1,funct3,5'd3));
      end
    end
    for(i=0;i<4;i=i+1) imem[p+i]=32'h00000013;
    if(expected_count!=190000) $fatal(1,"ALU generator count=%0d expected=190000",expected_count);
    #12 reset_n=1'b1;
    repeat(p+2) @(posedge clk);
    #1;
    if(expected_seen!=expected_count) $fatal(1,"ALU scoreboard saw %0d of %0d",expected_seen,expected_count);
    $display("PASS: full-core RV32I ALU %0d checks: 10,000 vectors each for 10 R-type and 9 I-type operations",expected_seen);
    $finish;
  end
endmodule
