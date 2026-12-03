`timescale 1ns/1ps
// 32x32 radix-4 modified Booth multiplier with carry-save reduction.
// 17 recoding groups are intentional: the extra top group preserves unsigned
// products when rhs[31]=1 while remaining zero for correctly sign-extended
// signed operands. The output is the exact 64-bit product.
module rv32m_booth_multiplier (
    input  logic [31:0] lhs,
    input  logic [31:0] rhs,
    input  logic        signed_a,
    input  logic        signed_b,
    output logic [63:0] product
);
    logic signed [33:0] a_ext;
    logic        [34:0] b_radix;
    logic signed [33:0] selected;
    logic        [63:0] pp [0:16];
    logic        [63:0] stage1 [0:11];
    logic        [63:0] stage2 [0:7];
    logic        [63:0] stage3 [0:5];
    logic        [63:0] stage4 [0:3];
    logic        [63:0] stage5 [0:2];
    logic        [63:0] stage6 [0:1];
    integer i;

    function automatic logic [63:0] csa_sum(
        input logic [63:0] x, input logic [63:0] y, input logic [63:0] z
    );
        csa_sum = x ^ y ^ z;
    endfunction

    function automatic logic [63:0] csa_carry(
        input logic [63:0] x, input logic [63:0] y, input logic [63:0] z
    );
        csa_carry = ((x & y) | (x & z) | (y & z)) << 1;
    endfunction

    always_comb begin
        a_ext = signed_a ? $signed({{2{lhs[31]}}, lhs})
                         : $signed({2'b00, lhs});
        b_radix = {signed_b ? {2{rhs[31]}} : 2'b00, rhs, 1'b0};

        // Booth digits: 000/111=0, 001/010=+A, 011=+2A,
        // 100=-2A, 101/110=-A. Group 16 is the required top extension.
        for (i = 0; i < 17; i = i + 1) begin
            selected = 34'sd0;
            case (b_radix[(2*i) +: 3])
                3'b001, 3'b010: selected = a_ext;
                3'b011:         selected = a_ext <<< 1;
                3'b100:         selected = -(a_ext <<< 1);
                3'b101, 3'b110: selected = -a_ext;
                default:        selected = 34'sd0;
            endcase
            pp[i] = {{30{selected[33]}}, selected} << (2*i);
        end

        // Carry-save compression: 17 -> 12 -> 8 -> 6 -> 4 -> 3 -> 2 rows.
        stage1[0]  = csa_sum(pp[0], pp[1], pp[2]);
        stage1[1]  = csa_carry(pp[0], pp[1], pp[2]);
        stage1[2]  = csa_sum(pp[3], pp[4], pp[5]);
        stage1[3]  = csa_carry(pp[3], pp[4], pp[5]);
        stage1[4]  = csa_sum(pp[6], pp[7], pp[8]);
        stage1[5]  = csa_carry(pp[6], pp[7], pp[8]);
        stage1[6]  = csa_sum(pp[9], pp[10], pp[11]);
        stage1[7]  = csa_carry(pp[9], pp[10], pp[11]);
        stage1[8]  = csa_sum(pp[12], pp[13], pp[14]);
        stage1[9]  = csa_carry(pp[12], pp[13], pp[14]);
        stage1[10] = pp[15];
        stage1[11] = pp[16];

        stage2[0] = csa_sum(stage1[0], stage1[1], stage1[2]);
        stage2[1] = csa_carry(stage1[0], stage1[1], stage1[2]);
        stage2[2] = csa_sum(stage1[3], stage1[4], stage1[5]);
        stage2[3] = csa_carry(stage1[3], stage1[4], stage1[5]);
        stage2[4] = csa_sum(stage1[6], stage1[7], stage1[8]);
        stage2[5] = csa_carry(stage1[6], stage1[7], stage1[8]);
        stage2[6] = csa_sum(stage1[9], stage1[10], stage1[11]);
        stage2[7] = csa_carry(stage1[9], stage1[10], stage1[11]);

        stage3[0] = csa_sum(stage2[0], stage2[1], stage2[2]);
        stage3[1] = csa_carry(stage2[0], stage2[1], stage2[2]);
        stage3[2] = csa_sum(stage2[3], stage2[4], stage2[5]);
        stage3[3] = csa_carry(stage2[3], stage2[4], stage2[5]);
        stage3[4] = stage2[6];
        stage3[5] = stage2[7];

        stage4[0] = csa_sum(stage3[0], stage3[1], stage3[2]);
        stage4[1] = csa_carry(stage3[0], stage3[1], stage3[2]);
        stage4[2] = csa_sum(stage3[3], stage3[4], stage3[5]);
        stage4[3] = csa_carry(stage3[3], stage3[4], stage3[5]);

        stage5[0] = csa_sum(stage4[0], stage4[1], stage4[2]);
        stage5[1] = csa_carry(stage4[0], stage4[1], stage4[2]);
        stage5[2] = stage4[3];

        stage6[0] = csa_sum(stage5[0], stage5[1], stage5[2]);
        stage6[1] = csa_carry(stage5[0], stage5[1], stage5[2]);

        product = stage6[0] + stage6[1];
    end
endmodule
