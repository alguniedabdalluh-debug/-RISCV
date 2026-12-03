`timescale 1ns/1ps
module tb_booth_multiplier;
  logic [31:0] a,b;
  logic signed_a,signed_b;
  logic [63:0] product;
  logic signed [63:0] expected_ss,expected_su,expected_us;
  logic [63:0] expected_uu;
  logic [31:0] directed [0:15];
  integer i,j,k,checks;
  logic [31:0] rng_state;

  rv32m_booth_radix4 dut(.a(a),.b(b),.signed_a(signed_a),.signed_b(signed_b),.product(product));

  function automatic [31:0] xorshift32(input logic [31:0] state);
    logic [31:0] x;
    begin
      x=state;
      x=x^(x<<13);
      x=x^(x>>17);
      x=x^(x<<5);
      xorshift32=x;
    end
  endfunction

  task automatic check_mode(input bit sa,input bit sb,input [63:0] expected,input [255:0] label_text);
    begin
      signed_a=sa; signed_b=sb; #1;
      if(product !== expected) begin
        $display("FAIL %0s sa=%0d sb=%0d a=%h b=%h expected=%h actual=%h",
                 label_text,sa,sb,a,b,expected,product);
        $fatal(1,"Booth multiplier mismatch");
      end
      checks=checks+1;
    end
  endtask

  task automatic check_all_modes;
    logic signed [63:0] aa_s,bb_s,bb_u;
    logic [63:0] aa_u,bb_uu;
    begin
      aa_s=$signed({{32{a[31]}},a});
      bb_s=$signed({{32{b[31]}},b});
      bb_u=$signed({32'b0,b});
      aa_u={32'b0,a};
      bb_uu={32'b0,b};
      expected_ss=aa_s*bb_s;
      expected_su=aa_s*bb_u;
      expected_us=$signed({32'b0,a})*bb_s;
      expected_uu=aa_u*bb_uu;
      check_mode(1,1,expected_ss,"signed x signed");
      check_mode(1,0,expected_su,"signed x unsigned");
      check_mode(0,1,expected_us,"unsigned x signed");
      check_mode(0,0,expected_uu,"unsigned x unsigned");
      // MUL returns the low word, independent of operand signedness.
      if(product[31:0] !== (a*b)) $fatal(1,"MUL low-word invariant failed");
    end
  endtask

  initial begin
    checks=0; rng_state=32'hc001d00d; a=0; b=0; signed_a=0; signed_b=0;
    directed[0]=32'h00000000; directed[1]=32'h00000001;
    directed[2]=32'h00000002; directed[3]=32'h00000003;
    directed[4]=32'h00000007; directed[5]=32'h0000000f;
    directed[6]=32'h00000010; directed[7]=32'h0000001f;
    directed[8]=32'h7fffffff; directed[9]=32'h80000000;
    directed[10]=32'h80000001; directed[11]=32'hffffffff;
    directed[12]=32'hfffffffe; directed[13]=32'h55555555;
    directed[14]=32'haaaaaaaa; directed[15]=32'hdeadbeef;

    // Icarus produces the compact directed-vector waveform. Verilator is
    // used for a full stress run without emitting a huge duplicate VCD.
    if (!$test$plusargs("NO_WAVEFORM")) begin
      $dumpfile("build/booth_radix4.vcd");
      $dumpvars(0,tb_booth_multiplier);
    end

    // Full directed cross-product: 256 pairs × all four signedness modes.
    for(i=0;i<16;i=i+1)
      for(j=0;j<16;j=j+1) begin
        a=directed[i]; b=directed[j]; check_all_modes();
      end

    // Keep the GTKWave trace compact; random stress still runs self-checking.
    if (!$test$plusargs("NO_WAVEFORM")) $dumpoff;
    // 100,000 deterministic pseudo-random operand pairs × 4 modes.
    for(k=0;k<100000;k=k+1) begin
      rng_state=xorshift32(rng_state); a=rng_state;
      rng_state=xorshift32(rng_state); b=rng_state; check_all_modes();
    end

    $display("PASS: radix-4 Booth multiplier: %0d signedness checks (%0d operand pairs)",
             checks,checks/4);
    $finish;
  end
endmodule
