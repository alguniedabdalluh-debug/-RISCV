`timescale 1ns/1ps
// Simulation-only direct-instruction-injection endpoint for TestRIG-style
// RVFI-DII tandem checking. Instructions arrive directly from the host;
// the architectural PC still advances normally inside the core.
module rv32_dii_endpoint_top (
  input  logic        clk,
  input  logic        reset_n,
  input  logic        ext_irq,
  input  logic [31:0] dii_insn,

  output logic [31:0] pc_debug,
  output logic [31:0] next_pc_debug,
  output logic [31:0] insn_debug,
  output logic [7:0]  rs1_addr_debug,
  output logic [7:0]  rs2_addr_debug,
  output logic [7:0]  rd_addr_debug,
  output logic [31:0] rs1_data_debug,
  output logic [31:0] rs2_data_debug,
  output logic [31:0] rd_data_debug,
  output logic        rd_write_debug,
  output logic [31:0] mem_addr_debug,
  output logic [63:0] mem_rdata_debug,
  output logic [63:0] mem_wdata_debug,
  output logic [7:0]  mem_rmask_debug,
  output logic [7:0]  mem_wmask_debug,
  output logic        trap_debug,
  output logic [31:0] trap_cause_debug,
  output logic [31:0] trap_value_debug,
  output logic [31:0] retired_count_debug
);
  localparam logic [31:0] DII_MEMORY_BASE = 32'h80000000;
  localparam integer DII_MEMORY_WORDS = 16384;

  logic [31:0] imem_addr, dmem_addr, dmem_wdata, dmem_rdata;
  logic imem_access_fault, dmem_access_fault;
  logic [3:0] dmem_wstrb;
  logic trap_taken;
  logic [31:0] dmem [0:DII_MEMORY_WORDS-1];
  logic [6:0] opcode;
  logic [2:0] funct3;
  logic [31:0] effective_address;
  logic [31:0] byte_mask;
  logic [31:0] shifted_read_word;
  logic [31:0] shifted_write_word;
  logic use_rs1, use_rs2, is_load, is_store;
  integer i;
  integer lane_shift;

  assign imem_access_fault = 1'b0; // Instructions are injected directly by the host.
  assign dmem_access_fault = !((dmem_addr >= DII_MEMORY_BASE) &&
                               ((dmem_addr - DII_MEMORY_BASE) < 32'd65536));
  assign opcode = dii_insn[6:0];
  assign funct3 = dii_insn[14:12];
  assign insn_debug = dii_insn;
  assign trap_debug = trap_taken;
  assign trap_cause_debug = u_core.trap_cause;
  assign trap_value_debug = u_core.trap_value;
  assign next_pc_debug = u_core.npc;
  assign effective_address = u_core.ea;

  // RVFI-DII EndOfTrace requires a complete reset, including all 64 KiB RAM.
  // This endpoint is a simulation harness and is not part of the FPGA top.
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      for (i = 0; i < DII_MEMORY_WORDS; i = i + 1)
        dmem[i] <= 32'b0;
    end else if ((dmem_addr >= DII_MEMORY_BASE) &&
                 ((dmem_addr - DII_MEMORY_BASE) < 32'd65536)) begin
      for (i = 0; i < 4; i = i + 1)
        if (dmem_wstrb[i])
          dmem[(dmem_addr - DII_MEMORY_BASE) >> 2][8*i +: 8]
            <= dmem_wdata[8*i +: 8];
    end
  end

  always_comb begin
    dmem_rdata = 32'b0;
    if ((dmem_addr >= DII_MEMORY_BASE) &&
        ((dmem_addr - DII_MEMORY_BASE) < 32'd65536))
      dmem_rdata = dmem[(dmem_addr - DII_MEMORY_BASE) >> 2];
  end

  // Register-source usage follows the instruction encoding. Unused operands
  // are reported as zero, as permitted by RVFI-DII.
  always_comb begin
    use_rs1 = 1'b0;
    use_rs2 = 1'b0;
    case (opcode)
      7'h33, 7'h13, 7'h03, 7'h23, 7'h63, 7'h67: use_rs1 = 1'b1;
      7'h73: if ((funct3 != 3'b000) && !funct3[2]) use_rs1 = 1'b1;
      default: ;
    endcase
    case (opcode)
      7'h33, 7'h23, 7'h63: use_rs2 = 1'b1;
      default: ;
    endcase
  end

  assign rs1_addr_debug = use_rs1 ? {3'b000, u_core.rs1} : 8'b0;
  assign rs2_addr_debug = use_rs2 ? {3'b000, u_core.rs2} : 8'b0;
  assign rs1_data_debug = use_rs1 ? u_core.a : 32'b0;
  assign rs2_data_debug = use_rs2 ? u_core.b : 32'b0;

  assign rd_write_debug = u_core.regwe && (u_core.rd != 5'd0) && !trap_taken;
  assign rd_addr_debug = rd_write_debug ? {3'b000, u_core.rd} : 8'b0;
  assign rd_data_debug = rd_write_debug ? u_core.rdval : 32'b0;

  assign is_load = (opcode == 7'h03);
  assign is_store = (opcode == 7'h23);
  assign mem_addr_debug = (is_load || is_store) ? effective_address : 32'b0;

  always_comb begin
    byte_mask = 32'b0;
    case (funct3)
      3'b000: byte_mask = 32'h000000ff;
      3'b001: byte_mask = 32'h0000ffff;
      3'b010: byte_mask = 32'hffffffff;
      3'b100: byte_mask = 32'h000000ff;
      3'b101: byte_mask = 32'h0000ffff;
      default: byte_mask = 32'b0;
    endcase
    lane_shift = effective_address[1:0] * 8;
    shifted_read_word = dmem_rdata >> lane_shift;
    shifted_write_word = dmem_wdata >> lane_shift;
    mem_rmask_debug = 8'b0;
    mem_wmask_debug = 8'b0;
    mem_rdata_debug = 64'b0;
    mem_wdata_debug = 64'b0;
    if (is_load && !trap_taken && (byte_mask != 0)) begin
      case (funct3)
        3'b000, 3'b100: mem_rmask_debug = 8'h01;
        3'b001, 3'b101: mem_rmask_debug = 8'h03;
        3'b010: mem_rmask_debug = 8'h0f;
        default: mem_rmask_debug = 8'h00;
      endcase
      mem_rdata_debug = {32'b0, (shifted_read_word & byte_mask)};
    end
    if (is_store && !trap_taken && (byte_mask != 0)) begin
      case (funct3)
        3'b000: mem_wmask_debug = 8'h01;
        3'b001: mem_wmask_debug = 8'h03;
        3'b010: mem_wmask_debug = 8'h0f;
        default: mem_wmask_debug = 8'h00;
      endcase
      mem_wdata_debug = {32'b0, (shifted_write_word & byte_mask)};
    end
  end

  rv32im_zicsr_singlecycle_core #(.RESET_PC(DII_MEMORY_BASE)) u_core (
    .clk(clk),
    .reset_n(reset_n),
    .ext_irq(ext_irq),
    .imem_addr(imem_addr),
    .imem_rdata(dii_insn),
    .imem_access_fault(imem_access_fault),
    .dmem_addr(dmem_addr),
    .dmem_wdata(dmem_wdata),
    .dmem_wstrb(dmem_wstrb),
    .dmem_rdata(dmem_rdata),
    .dmem_access_fault(dmem_access_fault),
    .trap_taken(trap_taken),
    .pc_debug(pc_debug),
    .retire_count_debug(retired_count_debug)
  );
endmodule
