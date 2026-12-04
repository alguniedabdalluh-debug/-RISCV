\`timescale 1ns/1ps
// Full-core RV32M randomized differential stress: 12,500 pairs x eight operations.
module tb_m_extension_full_random;
  logic imem_access_fault=0, dmem_access_fault=0;
  logic clk=0, reset_n=0, ext_irq=0;
  logic [31:0] imem_addr,imem_rdata,dmem_addr,dmem_wdata,dmem_rdata;
  logic [3:0] dmem_wstrb;
  logic trap_taken;
  logic [31:0] pc_debug,retire_count_debug;
  logic [31:0] imem[0:262143];
  logic [31:0] expected[0:99999],expected_pc[0:99999];
  logic [31:0] a_val,b_val,exp_val,rng_state;
  logic signed [63:0] product_ss,product_su;
  logic [63:0] product_uu;
  integer p,i,pair_index,op_index,expected_count,expected_seen;

  rv32im_zicsr_singlecycle_core dut(.*);
  always #5 clk=~clk;
  always_comb begin imem_rdata=imem[imem_addr[18:2]]; dmem_rdata=32'b0; end

  function automatic [31:0] xorshift32(input [31:0] value);
    reg [31:0] x;
    begin x=value;x=x^(x<<13);x=x^(x>>17);x=x^(x<<5);xorshift32=x;end
  endfunction
  function automatic [31:0] enc_r(input [6:0] f7,input [4:0] rs2,input [4:0] rs1,input [2:0] f3,input [4:0] rd);
    enc_r={f7,rs2,rs1,f3,rd,7'b0110011};
  endfunction
  task automatic emit(input [31:0] instruction);
    begin imem[p]=instruction;p=p+1;end
  endtask
  task automatic emit_li(input [4:0] rd,input [31:0] value);
    reg [19:0] upper;reg [11:0] lower;
    begin
      upper=(value+32'h00000800)>>12;lower=value[11:0];
      emit({upper,rd,7'b0110111});emit({lower,rd,3'b000,rd,7'b0010011});
    end
  endtask
  task automatic record_expected(input [31:0] value);
    begin expected[expected_count]=value;expected_pc[expected_count]=p*4;expected_count=expected_count+1;end
  endtask

  always @(posedge clk) begin
    if(reset_n) begin
      if(dut.exc) $fatal(1,"Unexpected RV32M trap PC=%08x insn=%08x",pc_debug,dut.insn);
      if(dut.op==7'b0110011 && dut.f7==7'b0000001) begin
        if(expected_seen>=expected_count) $fatal(1,"Unexpected extra RV32M op PC=%08x",pc_debug);
        if(pc_debug!==expected_pc[expected_seen] || dut.regwe!==1'b1 ||
           dut.rd!==5'd3 || dut.rdval!==expected[expected_seen])
          $fatal(1,"RV32M mismatch #%0d PC=%08x insn=%08x got=%08x expected=%08x",
                 expected_seen,pc_debug,dut.insn,dut.rdval,expected[expected_seen]);
        expected_seen=expected_seen+1;
      end
    end
  end

  initial begin
    p=0;expected_count=0;expected_seen=0;rng_state=32'h3C6EF372;
    for(pair_index=0;pair_index<12500;pair_index=pair_index+1) begin
      case(pair_index)
        0:begin a_val=0;b_val=0;end
        1:begin a_val=0;b_val=32'hFFFFFFFF;end
        2:begin a_val=32'hFFFFFFFF;b_val=0;end
        3:begin a_val=32'h80000000;b_val=32'hFFFFFFFF;end
        4:begin a_val=32'h80000000;b_val=1;end
        5:begin a_val=32'h7FFFFFFF;b_val=32'h80000000;end
        6:begin a_val=32'h7FFFFFFF;b_val=0;end
        7:begin a_val=32'h55555555;b_val=32'hAAAAAAAA;end
        8:begin a_val=32'h12345678;b_val=32'h87654321;end
        9:begin a_val=32'hDEADBEEF;b_val=32'h00010001;end
        10:begin a_val=32'h80000000;b_val=0;end
        11:begin a_val=1;b_val=32'hFFFFFFFF;end
        12:begin a_val=32'hFFFFFFFF;b_val=32'hFFFFFFFF;end
        13:begin a_val=32'h7FFFFFFF;b_val=2;end
        14:begin a_val=32'h80000001;b_val=3;end
        15:begin a_val=32'h0000FFFF;b_val=32'hFFFF0001;end
        16:begin a_val=32'h80000000;b_val=2;end
        17:begin a_val=32'h80000000;b_val=32'hFFFFFFFE;end
        18:begin a_val=32'h7FFFFFFF;b_val=3;end
        19:begin a_val=32'h7FFFFFFF;b_val=32'hFFFFFFFD;end
        default:begin rng_state=xorshift32(rng_state);a_val=rng_state;rng_state=xorshift32(rng_state);b_val=rng_state;end
      endcase
      emit_li(5'd1,a_val);emit_li(5'd2,b_val);
      product_ss=$signed({{32{a_val[31]}},a_val})*$signed({{32{b_val[31]}},b_val});
      product_su=$signed({{32{a_val[31]}},a_val})*$signed({32'b0,b_val});
      product_uu={32'b0,a_val}*{32'b0,b_val};
      for(op_index=0;op_index<8;op_index=op_index+1) begin
        case(op_index)
          0:exp_val=product_uu[31:0];
          1:exp_val=product_ss[63:32];
          2:exp_val=product_su[63:32];
          3:exp_val=product_uu[63:32];
          4:begin
            if(b_val==0) exp_val=32'hFFFFFFFF;
            else if(a_val==32'h80000000 && b_val==32'hFFFFFFFF) exp_val=32'h80000000;
            else exp_val=$signed(a_val)/$signed(b_val);
          end
          5:exp_val=(b_val==0)?32'hFFFFFFFF:(a_val/b_val);
          6:begin
            if(b_val==0) exp_val=a_val;
            else if(a_val==32'h80000000 && b_val==32'hFFFFFFFF) exp_val=0;
            else exp_val=$signed(a_val)%$signed(b_val);
          end
          default:exp_val=(b_val==0)?a_val:(a_val%b_val);
        endcase
        record_expected(exp_val);
        emit(enc_r(7'b0000001,5'd2,5'd1,op_index[2:0],5'd3));
      end
    end
    for(i=0;i<4;i=i+1) imem[p+i]=32'h00000013;
    if(expected_count!=100000) $fatal(1,"RV32M generator count=%0d expected=100000",expected_count);
    #12 reset_n=1'b1;
    repeat(p+2) @(posedge clk);
    #1;
    if(expected_seen!=expected_count) $fatal(1,"RV32M scoreboard saw %0d of %0d",expected_seen,expected_count);
    $display("PASS: full-core RV32M %0d checks: 12,500 operand pairs x eight operations",expected_seen);
    $finish;
  end
endmodule
