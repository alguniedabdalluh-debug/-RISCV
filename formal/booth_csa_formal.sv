// Formal combinational invariant for the Booth carry-save reduction tree.
// This proves only that the six CSA levels preserve the modular sum of the
// 17 generated partial products. It does NOT prove Booth recoding correctness
// or equivalence of the complete multiplier to the RISC-V multiplication spec.
module booth_csa_formal;
  (* anyconst *) logic [31:0] a;
  (* anyconst *) logic [31:0] b;
  (* anyconst *) logic signed_a;
  (* anyconst *) logic signed_b;
  logic [63:0] product;
  logic [67:0] partial_sum;
  integer i;

  rv32m_booth_radix4 dut (
    .a(a),
    .b(b),
    .signed_a(signed_a),
    .signed_b(signed_b),
    .product(product)
  );

  always @* begin
    partial_sum = '0;
    for (i = 0; i < 17; i = i + 1)
      partial_sum = partial_sum + dut.pp[i];

    // Every CSA compressor must preserve the sum modulo 2^68.
    assert (partial_sum == (dut.level6[0] + dut.level6[1]));
  end
endmodule
