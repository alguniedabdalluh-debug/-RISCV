`timescale 1ns/1ps
// Combinational radix-4 modified Booth multiplier.
// Supports independently signed/unsigned 32-bit operands and returns the
// complete modulo-2^64 product. The 17th recoding group handles unsigned MSB.
module rv32m_booth_radix4 (
  input  logic [31:0] a,
  input  logic [31:0] b,
  input  logic        signed_a,
  input  logic        signed_b,
  output logic [63:0] product
);
  logic signed [65:0] multiplicand;
  logic signed [65:0] partial;
  logic signed [65:0] accumulator;
  logic        [33:0] multiplier_ext;
  logic        [2:0]  booth_code;
  integer group_index;

  always_comb begin
    multiplicand = signed_a
      ? $signed({{34{a[31]}}, a})
      : $signed({34'b0, a});
    multiplier_ext = signed_b ? {{2{b[31]}}, b} : {2'b00, b};

    accumulator = '0;
    partial = '0;
    booth_code = '0;

    // Radix-4 modified Booth recoding: 17 overlapping groups for 32 bits.
    // Group 0 includes the implicit q[-1] = 0.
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

      accumulator = accumulator + (partial <<< (2*group_index));
    end

    product = accumulator[63:0];
  end
endmodule
