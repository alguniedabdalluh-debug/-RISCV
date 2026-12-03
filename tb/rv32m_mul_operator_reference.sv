// Test/synthesis-only behavioral multiplier baseline.
// This module is not instantiated by the production CPU.
`timescale 1ns/1ps
module rv32m_mul_operator_reference (
    input  logic [31:0] lhs,
    input  logic [31:0] rhs,
    input  logic        signed_a,
    input  logic        signed_b,
    output logic [63:0] product
);
    logic signed [32:0] a_ext;
    logic signed [32:0] b_ext;
    logic signed [65:0] full_product;

    always_comb begin
        a_ext = signed_a ? $signed({lhs[31], lhs}) : $signed({1'b0, lhs});
        b_ext = signed_b ? $signed({rhs[31], rhs}) : $signed({1'b0, rhs});
        full_product = a_ext * b_ext;
        product = full_product[63:0];
    end
endmodule
