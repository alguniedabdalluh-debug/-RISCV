// Formal combinational invariant for the Booth carry-save reduction tree.
// This proves only that the CSA levels preserve the modular sum of the
// 17 generated partial products. It does NOT prove Booth recoding correctness
// or equivalence of the complete multiplier to the RISC-V multiplication spec.
module booth_csa_formal;
  (* anyconst *) logic [31:0] a;
  (* anyconst *) logic [31:0] b;
  (* anyconst *) logic signed_a;
  (* anyconst *) logic signed_b;
  logic [63:0] product;
  logic [17*68-1:0] formal_pp_flat;
  logic [2*68-1:0] formal_level6_flat;
  logic [67:0] partial_sum;
  integer i;

  rv32m_booth_radix4 dut (
    .a(a),
    .b(b),
    .signed_a(signed_a),
    .signed_b(signed_b),
    .product(product),
    .formal_pp_flat(formal_pp_flat),
    .formal_level6_flat(formal_level6_flat)
  );

  always @* begin
    partial_sum = '0;
    for (i = 0; i < 17; i = i + 1)
      partial_sum = partial_sum + formal_pp_flat[i*68 +: 68];

    // The packed views are direct DUT signals, not hierarchical array selects.
    assert (partial_sum ==
      (formal_level6_flat[0 +: 68] + formal_level6_flat[68 +: 68]));
  end
endmodule
