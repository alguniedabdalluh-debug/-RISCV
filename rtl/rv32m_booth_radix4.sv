`timescale 1ns/1ps
// Combinational radix-4 modified Booth multiplier.
// 17 Booth partial products are compressed through a balanced 3:2 CSA tree,
// followed by one carry-propagate adder. Operand signedness is independent.
module rv32m_booth_radix4 (
  input  logic [31:0] a,
  input  logic [31:0] b,
  input  logic        signed_a,
  input  logic        signed_b,
  output logic [63:0] product
`ifdef FORMAL
  , output wire [17*68-1:0] formal_pp_flat,
    output wire [2*68-1:0] formal_level6_flat
`endif
);
  logic signed [67:0] multiplicand;
  logic signed [67:0] partial;
  logic        [33:0] multiplier_ext;
  logic        [2:0]  booth_code;
  logic        [67:0] pp [0:16];
  logic        [67:0] level1 [0:11];
  logic        [67:0] level2 [0:7];
  logic        [67:0] level3 [0:5];
  logic        [67:0] level4 [0:3];
  logic        [67:0] level5 [0:2];
  logic        [67:0] level6 [0:1];
  logic        [135:0] csa_result;
  integer group_index;
  integer k;

  function automatic [135:0] compress3(
    input logic [67:0] x,
    input logic [67:0] y,
    input logic [67:0] z
  );
    logic [67:0] sum_bits;
    logic [67:0] carry_bits;
    begin
      sum_bits   = x ^ y ^ z;
      carry_bits = ((x & y) | (x & z) | (y & z)) << 1;
      compress3 = {sum_bits, carry_bits};
    end
  endfunction

`ifdef FORMAL
  // Export packed views of internal CSA rows only in the formal build.
  // This avoids unsupported hierarchical selects of unpacked arrays in Yosys.
  genvar formal_pp_index;
  genvar formal_level_index;
  generate
    for (formal_pp_index = 0; formal_pp_index < 17; formal_pp_index = formal_pp_index + 1) begin : g_formal_pp
      assign formal_pp_flat[formal_pp_index*68 +: 68] = pp[formal_pp_index];
    end
    for (formal_level_index = 0; formal_level_index < 2; formal_level_index = formal_level_index + 1) begin : g_formal_level6
      assign formal_level6_flat[formal_level_index*68 +: 68] = level6[formal_level_index];
    end
  endgenerate
`endif

  always @* begin
    multiplicand = signed_a
      ? $signed({{36{a[31]}}, a})
      : $signed({36'b0, a});
    multiplier_ext = signed_b ? {{2{b[31]}}, b} : {2'b00, b};

    partial = '0;
    booth_code = '0;
    csa_result = '0;
    for (k = 0; k < 17; k = k + 1) pp[k] = '0;
    for (k = 0; k < 12; k = k + 1) level1[k] = '0;
    for (k = 0; k < 8; k = k + 1) level2[k] = '0;
    for (k = 0; k < 6; k = k + 1) level3[k] = '0;
    for (k = 0; k < 4; k = k + 1) level4[k] = '0;
    for (k = 0; k < 3; k = k + 1) level5[k] = '0;
    for (k = 0; k < 2; k = k + 1) level6[k] = '0;

    // Radix-4 recoding: 17 groups include the unsigned top-bit correction.
    for (group_index = 0; group_index < 17; group_index = group_index + 1) begin
      if (group_index == 0)
        booth_code = {multiplier_ext[1:0], 1'b0};
      else
        booth_code = {
          multiplier_ext[(2*group_index)+1],
          multiplier_ext[2*group_index],
          multiplier_ext[(2*group_index)-1]
        };

      case (booth_code)
        3'b001, 3'b010: partial = multiplicand;
        3'b011:         partial = multiplicand <<< 1;
        3'b100:         partial = -(multiplicand <<< 1);
        3'b101, 3'b110: partial = -multiplicand;
        default:        partial = '0;
      endcase
      pp[group_index] = partial <<< (2*group_index);
    end

    // Level 1: 17 -> 12 rows (5 compressors + 2 pass-through rows).
    for (k = 0; k < 5; k = k + 1) begin
      csa_result = compress3(pp[3*k], pp[3*k+1], pp[3*k+2]);
      level1[2*k]   = csa_result[135:68];
      level1[2*k+1] = csa_result[67:0];
    end
    level1[10] = pp[15];
    level1[11] = pp[16];

    // Level 2: 12 -> 8 rows.
    for (k = 0; k < 4; k = k + 1) begin
      csa_result = compress3(level1[3*k], level1[3*k+1], level1[3*k+2]);
      level2[2*k]   = csa_result[135:68];
      level2[2*k+1] = csa_result[67:0];
    end

    // Level 3: 8 -> 6 rows (two pass-through rows).
    for (k = 0; k < 2; k = k + 1) begin
      csa_result = compress3(level2[3*k], level2[3*k+1], level2[3*k+2]);
      level3[2*k]   = csa_result[135:68];
      level3[2*k+1] = csa_result[67:0];
    end
    level3[4] = level2[6];
    level3[5] = level2[7];

    // Level 4: 6 -> 4 rows.
    for (k = 0; k < 2; k = k + 1) begin
      csa_result = compress3(level3[3*k], level3[3*k+1], level3[3*k+2]);
      level4[2*k]   = csa_result[135:68];
      level4[2*k+1] = csa_result[67:0];
    end

    // Level 5: 4 -> 3 rows (one pass-through row).
    csa_result = compress3(level4[0], level4[1], level4[2]);
    level5[0] = csa_result[135:68];
    level5[1] = csa_result[67:0];
    level5[2] = level4[3];

    // Level 6: 3 -> 2 rows, then a single final carry-propagate adder.
    csa_result = compress3(level5[0], level5[1], level5[2]);
    level6[0] = csa_result[135:68];
    level6[1] = csa_result[67:0];

    product = level6[0][63:0] + level6[1][63:0];
  end
endmodule
