`timescale 1ns/1ps
module tb_m_extension;
  logic imem_access_fault = 1'b0;
  logic dmem_access_fault = 1'b0;
  logic clk=0, reset_n=0, ext_irq=0;
  logic [31:0] imem_addr, imem_rdata, dmem_addr, dmem_wdata, dmem_rdata;
  logic [3:0] dmem_wstrb;
  logic trap_taken;
  logic [31:0] pc_debug, retire_count_debug;
  logic [31:0] imem [0:4095];
  logic [31:0] dmem [0:4095];
  logic [31:0] expected [0:1599];
  logic [31:0] a_val, b_val;
  logic signed [63:0] product_ss, product_su;
  logic [63:0] product_uu;
  logic [31:0] exp_val;
  integer p, i, j, pair_index, op_index, result_count;
  integer seed;

  rv32im_zicsr_singlecycle_core dut(.*);
  always #5 clk=~clk;
  always @* begin
    imem_rdata=imem[imem_addr[13:2]];
    dmem_rdata=dmem[dmem_addr[13:2]];
  end
  always @(posedge clk) begin
    if(reset_n)
      for(j=0;j<4;j=j+1)
        if(dmem_wstrb[j])
          dmem[dmem_addr[13:2]][8*j+:8] <= dmem_wdata[8*j+:8];
  end

  function automatic [31:0] enc_r(input [6:0] f7,input [4:0] r2,
                                  input [4:0] r1,input [2:0] f3,
                                  input [4:0] rd);
    enc_r={f7,r2,r1,f3,rd,7'b0110011};
  endfunction

  function automatic [31:0] enc_s(input [11:0] off,input [4:0] r2,
                                  input [4:0] r1);
    enc_s={off[11:5],r2,r1,3'b010,off[4:0],7'b0100011};
  endfunction

  task automatic emit_load(input [4:0] rid,input [31:0] value);
    reg [19:0] upper;
    reg [11:0] lower;
    begin
      upper=(value+32'h00000800)>>12;
      lower=value[11:0];
      imem[p]={upper,rid,7'b0110111}; p=p+1;
      imem[p]={lower,rid,3'b000,rid,7'b0010011}; p=p+1;
    end
  endtask

  initial begin
    p=0; result_count=0; seed=32'h6a09e667;
    for(i=0;i<4096;i=i+1) begin imem[i]=32'h00000013; dmem[i]=0; end

    emit_load(5'd4,32'h00001000); // second result-memory bank
    emit_load(5'd5,32'h00002000); // third result-memory bank
    emit_load(5'd6,32'h00003000); // fourth result-memory bank
    for(pair_index=0;pair_index<200;pair_index=pair_index+1) begin
      case(pair_index)
        0: begin a_val=0; b_val=0; end
        1: begin a_val=0; b_val=32'hffffffff; end
        2: begin a_val=32'hffffffff; b_val=0; end
        3: begin a_val=32'h80000000; b_val=32'hffffffff; end
        4: begin a_val=32'h80000000; b_val=1; end
        5: begin a_val=32'h7fffffff; b_val=32'h80000000; end
        6: begin a_val=32'h7fffffff; b_val=0; end
        7: begin a_val=32'h55555555; b_val=32'haaaaaaaa; end
        8: begin a_val=32'h12345678; b_val=32'h87654321; end
        9: begin a_val=32'hdeadbeef; b_val=32'h00010001; end
        10: begin a_val=32'h80000000; b_val=0; end
        11: begin a_val=32'h00000001; b_val=32'hffffffff; end
        12: begin a_val=32'hffffffff; b_val=32'hffffffff; end
        13: begin a_val=32'h7fffffff; b_val=32'h00000002; end
        14: begin a_val=32'h80000001; b_val=32'h00000003; end
        15: begin a_val=32'h0000ffff; b_val=32'hffff0001; end
        16: begin a_val=32'h80000000; b_val=32'h00000002; end
        17: begin a_val=32'h80000000; b_val=32'hfffffffe; end
        18: begin a_val=32'h7fffffff; b_val=32'h00000003; end
        19: begin a_val=32'h7fffffff; b_val=32'hfffffffd; end
        20: begin a_val=32'h00000003; b_val=32'h00000002; end
        21: begin a_val=32'hfffffffd; b_val=32'h00000002; end
        22: begin a_val=32'h00000005; b_val=32'hfffffffe; end
        23: begin a_val=32'hfffffffb; b_val=32'hfffffffe; end
        24: begin a_val=32'h00000010; b_val=32'h00000004; end
        25: begin a_val=32'h00000011; b_val=32'h00000004; end
        26: begin a_val=32'h0000001f; b_val=32'h00000008; end
        27: begin a_val=32'hffffffff; b_val=32'h00000002; end
        28: begin a_val=32'h80000000; b_val=32'h00000000; end
        29: begin a_val=32'h00000000; b_val=32'h80000000; end
        30: begin a_val=32'hffffffff; b_val=32'h80000000; end
        31: begin a_val=32'h80000001; b_val=32'hffffffff; end
        default: begin a_val=$urandom(seed); b_val=$urandom(seed); end
      endcase

      emit_load(5'd1,a_val);
      emit_load(5'd2,b_val);
      product_ss=$signed({{32{a_val[31]}},a_val})*
                 $signed({{32{b_val[31]}},b_val});
      product_su=$signed({{32{a_val[31]}},a_val})*
                 $signed({32'b0,b_val});
      product_uu={32'b0,a_val}*{32'b0,b_val};

      for(op_index=0;op_index<8;op_index=op_index+1) begin
        case(op_index)
          0: exp_val=product_uu[31:0];
          1: exp_val=product_ss[63:32];
          2: exp_val=product_su[63:32];
          3: exp_val=product_uu[63:32];
          4: begin
            if(b_val==0) exp_val=32'hffffffff;
            else if(a_val==32'h80000000 && b_val==32'hffffffff) exp_val=a_val;
            else exp_val=$signed(a_val)/$signed(b_val);
          end
          5: exp_val=(b_val==0)?32'hffffffff:(a_val/b_val);
          6: begin
            if(b_val==0) exp_val=a_val;
            else if(a_val==32'h80000000 && b_val==32'hffffffff) exp_val=0;
            else exp_val=$signed(a_val)%$signed(b_val);
          end
          default: exp_val=(b_val==0)?a_val:(a_val%b_val);
        endcase
        expected[result_count]=exp_val;
        imem[p]=enc_r(7'b0000001,5'd2,5'd1,op_index[2:0],5'd3); p=p+1;
        if(result_count<512) imem[p]=enc_s(result_count*4,5'd3,5'd0);
        else if(result_count<1024) imem[p]=enc_s((result_count-512)*4,5'd3,5'd4);
        else if(result_count<1536) imem[p]=enc_s((result_count-1024)*4,5'd3,5'd5);
        else imem[p]=enc_s((result_count-1536)*4,5'd3,5'd6);
        p=p+1;
        result_count=result_count+1;
      end
    end

    #12 reset_n=1;
    repeat(p+3) @(posedge clk);
    #1;
    for(i=0;i<result_count;i=i+1) begin
      if(dmem[(i<512)?i:((i<1024)?(i+512):((i<1536)?(i+1024):(i+1536)))]!==expected[i]) begin
        $display("M-extension mismatch index=%0d expected=%h actual=%h",i,expected[i],dmem[(i<512)?i:((i<1024)?(i+512):((i<1536)?(i+1024):(i+1536)))]);
        $display("PC=%h retired=%0d",pc_debug,retire_count_debug);
        $fatal(1,"M-extension differential test failed");
      end
    end
    $display("PASS: %0d RV32M differential results across 200 operand pairs",result_count);
    $finish;
  end
endmodule
