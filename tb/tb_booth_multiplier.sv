`timescale 1ns/1ps
module tb_booth_multiplier;
    logic [31:0] lhs, rhs;
    logic signed_a, signed_b;
    logic [63:0] product;
    logic signed [63:0] ref_a, ref_b;
    logic [63:0] expected;
    logic [31:0] vectors [0:23];
    integer i, j, mode, random_index;
    integer seed;
    integer checks;
    integer group_index;
    logic [7:0] booth_codes_seen;

    rv32m_booth_multiplier dut(
        .lhs(lhs), .rhs(rhs),
        .signed_a(signed_a), .signed_b(signed_b),
        .product(product)
    );

    task automatic check_pair(input logic [31:0] aa, input logic [31:0] bb);
        begin
            lhs = aa;
            rhs = bb;
            for (mode = 0; mode < 4; mode = mode + 1) begin
                signed_a = mode[1];
                signed_b = mode[0];
                ref_a = signed_a ? $signed({{32{aa[31]}}, aa}) : $signed({32'b0, aa});
                ref_b = signed_b ? $signed({{32{bb[31]}}, bb}) : $signed({32'b0, bb});
                expected = ref_a * ref_b;
                #1;
                if (product !== expected) begin
                    $display("BOOTH MISMATCH a=%h b=%h signed_a=%0d signed_b=%0d expected=%h actual=%h",
                             aa, bb, signed_a, signed_b, expected, product);
                    $fatal(1, "Radix-4 Booth multiplier mismatch");
                end
                for (group_index = 0; group_index < 17; group_index = group_index + 1)
                    booth_codes_seen[dut.b_radix[(2*group_index) +: 3]] = 1'b1;
                checks = checks + 1;
            end
        end
    endtask

    initial begin
        $dumpfile("build/booth_multiplier.vcd");
        $dumpvars(0, tb_booth_multiplier);
        checks = 0;
        booth_codes_seen = 8'b0;
        seed = 32'h243f6a88;

        vectors[0]=32'h00000000; vectors[1]=32'h00000001;
        vectors[2]=32'h00000002; vectors[3]=32'h00000003;
        vectors[4]=32'h00000004; vectors[5]=32'h00000007;
        vectors[6]=32'h0000000f; vectors[7]=32'h00000010;
        vectors[8]=32'h00007fff; vectors[9]=32'h00008000;
        vectors[10]=32'h0000ffff; vectors[11]=32'h00010001;
        vectors[12]=32'h40000000; vectors[13]=32'h55555555;
        vectors[14]=32'h7fffffff; vectors[15]=32'h80000000;
        vectors[16]=32'h80000001; vectors[17]=32'haaaaaaaa;
        vectors[18]=32'hc0000000; vectors[19]=32'hcccccccc;
        vectors[20]=32'hdeadbeef; vectors[21]=32'hffff0001;
        vectors[22]=32'hfffffffe; vectors[23]=32'hffffffff;

        // Cross-product of directed values covers every Booth recoding group,
        // sign transitions, powers of two, and unsigned/signed extremes.
        for (i = 0; i < 24; i = i + 1)
            for (j = 0; j < 24; j = j + 1)
                check_pair(vectors[i], vectors[j]);

        // Keep the GTKWave trace compact and human-inspectable: retain the
        // complete directed corner-case sweep, then stop dumping before fuzzing.
        $dumpoff;

        // Deterministic pseudo-random regression; four signedness modes per pair.
        for (random_index = 0; random_index < 100000; random_index = random_index + 1) begin
            check_pair($urandom(seed), $urandom(seed));
        end

        if (booth_codes_seen !== 8'hff) begin
            $display("Booth code coverage missing: %b", booth_codes_seen);
            $fatal(1, "Not all eight Booth recoding codes were exercised");
        end
        $display("PASS: Booth unit verified with %0d exact 64-bit comparisons (%0d directed pairs + 100000 random pairs, all 4 signedness modes; all 8 Booth codes covered)",
                 checks, 24*24);
        $dumpoff;
        $finish;
    end
endmodule
