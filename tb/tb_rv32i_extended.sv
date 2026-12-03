`timescale 1ns/1ps
module tb_rv32i_extended;
  logic imem_access_fault = 1'b0;
  logic dmem_access_fault = 1'b0;
  logic clk=0, reset_n=0, ext_irq=0;
  logic [31:0] imem_addr, imem_rdata, dmem_addr, dmem_wdata, dmem_rdata;
  logic [3:0] dmem_wstrb;
  logic trap_taken;
  logic [31:0] pc_debug, retire_count_debug;
  logic [31:0] imem [0:255];
  logic [31:0] dmem [0:16383];
  localparam logic [31:0] DMEM_BASE = 32'h80000000;
  integer p,i,j,jal_index,auipc_index;

  rv32im_zicsr_singlecycle_core dut(.*);
  rv32_retirement_trace_monitor #(.TRACE_PATH("build/rv32i_extended_trace.csv")) u_retirement_trace(
    .clk(clk), .reset_n(reset_n),
    .pc(dut.pc), .instruction(dut.insn), .next_pc(dut.npc),
    .rd(dut.rd), .reg_write_intent(dut.regwe), .rd_value(dut.rdval),
    .trap(dut.exc), .trap_cause(dut.trap_cause), .trap_value(dut.trap_value),
    .effective_address(dut.ea), .memory_address(dmem_addr),
    .memory_read_data(dmem_rdata), .memory_write_data(dmem_wdata),
    .memory_write_strobes(dmem_wstrb), .csr_write(dut.csrwe),
    .csr_address(dut.ca), .csr_old_value(dut.csr_old), .csr_new_value(dut.csr_new),
    .mstatus(dut.mstatus), .mepc(dut.mepc), .mcause(dut.mcause), .mtval(dut.mtval),
    .retired_count(retire_count_debug), .x0_is_zero(dut.x[0] == 32'b0)
  );
  always #5 clk=~clk;
  always @* begin
    imem_rdata=imem[imem_addr[9:2]];
    dmem_rdata=32'b0;
    if ((dmem_addr >= DMEM_BASE) &&
        ((dmem_addr - DMEM_BASE) < 32'd65536))
      dmem_rdata=dmem[(dmem_addr - DMEM_BASE) >> 2];
  end
  always @(posedge clk) begin
    if(reset_n && (dmem_addr >= DMEM_BASE) &&
       ((dmem_addr - DMEM_BASE) < 32'd65536))
      for(j=0;j<4;j=j+1)
        if(dmem_wstrb[j])
          dmem[(dmem_addr - DMEM_BASE) >> 2][8*j+:8] <= dmem_wdata[8*j+:8];
  end

  function automatic [31:0] enc_i(input [11:0] imm,input [4:0] rs1,
                                  input [2:0] f3,input [4:0] rd,
                                  input [6:0] opcode);
    enc_i={imm,rs1,f3,rd,opcode};
  endfunction
  function automatic [31:0] enc_r(input [6:0] f7,input [4:0] rs2,
                                  input [4:0] rs1,input [2:0] f3,
                                  input [4:0] rd);
    enc_r={f7,rs2,rs1,f3,rd,7'b0110011};
  endfunction
  function automatic [31:0] enc_s(input [11:0] imm,input [4:0] rs2,
                                  input [4:0] rs1,input [2:0] f3);
    enc_s={imm[11:5],rs2,rs1,f3,imm[4:0],7'b0100011};
  endfunction
  function automatic [31:0] enc_b(input [12:0] imm,input [4:0] rs2,
                                  input [4:0] rs1,input [2:0] f3);
    enc_b={imm[12],imm[10:5],rs2,rs1,f3,imm[4:1],imm[11],7'b1100011};
  endfunction
  function automatic [31:0] enc_j(input [20:0] imm,input [4:0] rd);
    enc_j={imm[20],imm[10:1],imm[11],imm[19:12],rd,7'b1101111};
  endfunction
  task automatic emit(input [31:0] instruction);
    begin imem[p]=instruction; p=p+1; end
  endtask
  task automatic ck(input bit ok,input [255:0] msg);
    if(!ok) begin $display("FAIL %0s pc=%h",msg,pc_debug); $fatal(1); end
  endtask

  initial begin
    p=0; jal_index=0; auipc_index=0;
    for(i=0;i<256;i=i+1) imem[i]=32'h00000013;
    for(i=0;i<16384;i=i+1) dmem[i]=32'b0;

    emit({20'h80000,5'd1,7'b0110111});                         // LUI x1,0x80000000
    emit(enc_i(12'd1,5'd0,3'b000,5'd2,7'b0010011));          // ADDI x2,1
    emit(enc_r(7'b0100000,5'd2,5'd1,3'b101,5'd3));           // SRA x3,x1,x2
    emit(enc_i(12'd2,5'd2,3'b010,5'd4,7'b0010011));          // SLTI x4,x2,2
    emit(enc_i(12'hfff,5'd1,3'b011,5'd5,7'b0010011));        // SLTIU x5,x1,-1
    emit(enc_i(12'h01f,5'd2,3'b001,5'd6,7'b0010011));        // SLLI x6,x2,31
    emit(enc_i(12'h01f,5'd1,3'b101,5'd7,7'b0010011));        // SRLI x7,x1,31

    emit({20'h80000,5'd8,7'b0110111});                       // base = 0x80000000
    emit(enc_i(12'd64,5'd8,3'b000,5'd8,7'b0010011));         // base = 0x80000040
    emit({20'h89abd,5'd9,7'b0110111});                       // LUI x9
    emit(enc_i(12'hdef,5'd9,3'b000,5'd9,7'b0010011));        // ADDI x9,x9,-529
    emit(enc_s(12'd0,5'd9,5'd8,3'b010));                     // SW
    emit(enc_i(12'd0,5'd8,3'b000,5'd10,7'b0000011));         // LB
    emit(enc_i(12'd0,5'd8,3'b001,5'd11,7'b0000011));         // LH
    emit(enc_i(12'd1,5'd8,3'b100,5'd12,7'b0000011));         // LBU
    emit(enc_i(12'd2,5'd8,3'b101,5'd13,7'b0000011));         // LHU
    emit(enc_s(12'd1,5'd2,5'd8,3'b000));                     // SB lane 1
    emit(enc_i(12'd2,5'd8,3'b001,5'd14,7'b0000011));         // LH upper half
    emit(enc_s(12'd2,5'd2,5'd8,3'b001));                     // SH lane 2
    emit(enc_i(12'd2,5'd8,3'b101,5'd15,7'b0000011));         // LHU after SH
    emit(enc_i(12'd1,5'd8,3'b000,5'd16,7'b0000011));         // LB after SB

    emit(enc_i(12'd4,5'd8,3'b000,5'd8,7'b0010011));         // second word at base + 4
    emit(enc_s(12'd0,5'd2,5'd8,3'b000));                     // SB lane 0
    emit(enc_s(12'd1,5'd2,5'd8,3'b000));                     // SB lane 1
    emit(enc_s(12'd2,5'd2,5'd8,3'b000));                     // SB lane 2
    emit(enc_s(12'd3,5'd2,5'd8,3'b000));                     // SB lane 3
    emit(enc_i(12'd0,5'd8,3'b100,5'd28,7'b0000011));         // LBU lane 0
    emit(enc_i(12'd1,5'd8,3'b100,5'd29,7'b0000011));         // LBU lane 1
    emit(enc_i(12'd2,5'd8,3'b100,5'd30,7'b0000011));         // LBU lane 2
    emit(enc_i(12'd3,5'd8,3'b100,5'd31,7'b0000011));         // LBU lane 3

    emit(enc_i(12'd4,5'd8,3'b000,5'd8,7'b0010011));         // halfword test word at base + 8
    emit(enc_s(12'd0,5'd2,5'd8,3'b001));                     // SH lane 0
    emit(enc_s(12'd2,5'd2,5'd8,3'b001));                     // SH lane 1
    emit(enc_i(12'd2,5'd8,3'b101,5'd15,7'b0000011));         // LHU upper halfword

    // Exercise the final word of the full 64 KiB TestRIG RAM window.
    emit({20'h80010,5'd24,7'b0110111});                       // LUI x24,0x80010000
    emit(enc_i(12'hffc,5'd24,3'b000,5'd24,7'b0010011));       // x24 = 0x8000FFFC
    emit(enc_s(12'd0,5'd2,5'd24,3'b010));                    // SW at final word
    emit(enc_i(12'd0,5'd24,3'b010,5'd16,7'b0000011));        // LW final word
    emit(enc_s(12'd3,5'd2,5'd24,3'b000));                    // SB final byte lane
    emit(enc_i(12'd3,5'd24,3'b100,5'd16,7'b0000011));        // LBU final byte lane
    emit(enc_s(12'd2,5'd2,5'd24,3'b001));                    // SH upper halfword
    emit(enc_i(12'd2,5'd24,3'b101,5'd16,7'b0000011));        // LHU upper halfword

    emit(enc_b(13'd8,5'd0,5'd2,3'b001));                     // BNE taken
    emit(enc_i(12'd99,5'd0,3'b000,5'd17,7'b0010011));       // skipped
    emit(enc_i(12'd1,5'd0,3'b000,5'd17,7'b0010011));        // target
    emit(enc_b(13'd8,5'd0,5'd2,3'b000));                     // BEQ not taken
    emit(enc_i(12'd2,5'd0,3'b000,5'd18,7'b0010011));
    emit(enc_b(13'd8,5'd2,5'd1,3'b100));                     // BLT taken
    emit(enc_i(12'd99,5'd0,3'b000,5'd19,7'b0010011));       // skipped
    emit(enc_i(12'd3,5'd0,3'b000,5'd19,7'b0010011));        // target
    emit(enc_b(13'd8,5'd1,5'd2,3'b101));                     // BGE taken
    emit(enc_i(12'd99,5'd0,3'b000,5'd20,7'b0010011));       // skipped
    emit(enc_i(12'd4,5'd0,3'b000,5'd20,7'b0010011));        // target
    emit(enc_b(13'd8,5'd1,5'd2,3'b110));                     // BLTU taken
    emit(enc_i(12'd99,5'd0,3'b000,5'd21,7'b0010011));       // skipped
    emit(enc_i(12'd5,5'd0,3'b000,5'd21,7'b0010011));        // target
    emit(enc_b(13'd8,5'd2,5'd1,3'b111));                     // BGEU taken
    emit(enc_i(12'd99,5'd0,3'b000,5'd22,7'b0010011));       // skipped
    emit(enc_i(12'd6,5'd0,3'b000,5'd22,7'b0010011));        // target

    jal_index=p;
    emit(enc_j(21'd8,5'd23));                               // JAL
    emit(enc_i(12'd99,5'd0,3'b000,5'd24,7'b0010011));       // skipped
    emit(enc_i(12'd7,5'd0,3'b000,5'd24,7'b0010011));        // target
    auipc_index=p;
    emit({20'd0,5'd25,7'b0010111});                          // AUIPC x25,0
    emit(enc_i(12'd17,5'd25,3'b000,5'd25,7'b0010011));      // odd target; JALR must clear bit 0
    emit(enc_i(12'd0,5'd25,3'b000,5'd26,7'b1100111));       // JALR x26,0(x25)
    emit(enc_i(12'd99,5'd0,3'b000,5'd27,7'b0010011));       // skipped
    emit(enc_i(12'd8,5'd0,3'b000,5'd27,7'b0010011));        // target

    #12 reset_n=1;
    repeat(p+3) @(posedge clk);
    #1;
    ck(dut.x[1]===32'h80000000,"LUI upper sign bit");
    ck(dut.x[2]===32'd1,"ADDI");
    ck(dut.x[3]===32'hc0000000,"SRA");
    ck(dut.x[4]===32'd1,"SLTI");
    ck(dut.x[5]===32'd1,"SLTIU");
    ck(dut.x[6]===32'h80000000,"SLLI");
    ck(dut.x[7]===32'd1,"SRLI");
    ck(dut.x[9]===32'h89abcdef,"LUI plus ADDI reconstruction");
    ck(dut.x[10]===32'hffffffef,"LB sign extension");
    ck(dut.x[11]===32'hffffcdef,"LH sign extension");
    ck(dut.x[12]===32'h000000cd,"LBU zero extension");
    ck(dut.x[13]===32'h000089ab,"LHU upper lane");
    ck(dut.x[14]===32'hffff89ab,"LH upper lane sign extension");
    ck(dut.x[15]===32'd1,"LHU upper half after SH");
    ck(dut.x[16]===32'd1,"LB modified byte");
    ck(dut.x[17]===32'd1,"BNE");
    ck(dut.x[18]===32'd2,"BEQ not taken");
    ck(dut.x[19]===32'd3,"BLT");
    ck(dut.x[20]===32'd4,"BGE");
    ck(dut.x[21]===32'd5,"BLTU");
    ck(dut.x[22]===32'd6,"BGEU");
    ck(dut.x[23]===((jal_index+1)*4),"JAL link address");
    ck(dut.x[24]===32'd7,"JAL target");
    ck(dut.x[25]===((auipc_index*4)+17),"AUIPC plus odd JALR target source");
    ck(dut.x[26]===((auipc_index+3)*4),"JALR link address");
    ck(dut.x[27]===32'd8,"JALR target");
    ck(dut.x[28]===32'd1 && dut.x[29]===32'd1 &&
       dut.x[30]===32'd1 && dut.x[31]===32'd1,"all byte write/read lanes");
    ck(dmem[16]===32'h000101ef,"SB/SH lane placement");
    ck(dmem[17]===32'h01010101,"all SB lanes");
    ck(dmem[18]===32'h00010001,"both SH lanes");
    ck(dmem[16383]===32'h00010001,"64 KiB RAM final-word SW/SB/SH lane behavior");
    ck(dut.x[0]===32'd0,"x0 hardwired zero");
    $display("PASS: extended RV32I ALU, load/store lanes, branches, JAL/JALR, and U-type tests");
    $finish;
  end
endmodule
