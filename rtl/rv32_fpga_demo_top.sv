`timescale 1ns/1ps
// Platform-neutral FPGA demonstration system.
// Instruction and data memories are mapped at RESET_PC. Both reads are
// combinational to honor the existing single-cycle core memory contract.
module rv32_fpga_demo_top #(
  parameter logic [31:0] RESET_PC = 32'h80000000,
  parameter integer IMEM_WORDS = 256,
  parameter integer DMEM_WORDS = 16384
) (
  input  logic       clk,
  input  logic       reset_n,
  input  logic       ext_irq,
  output logic [7:0] led,
  output logic [31:0] pc_debug,
  output logic [31:0] retired_count_debug
);
  localparam logic [31:0] NOP = 32'h00000013;
  logic [31:0] imem [0:IMEM_WORDS-1];
  logic [31:0] dmem [0:DMEM_WORDS-1];
  logic [31:0] imem_addr, imem_rdata;
  logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
  logic [3:0] dmem_wstrb;
  logic trap_taken;
  integer init_index;
  integer lane_index;

  // Firmware is loaded from a Quartus-compatible HEX file. The unused ROM
  // words are initialized to ADDI x0,x0,0 (NOP).
  initial begin
    for (init_index = 0; init_index < IMEM_WORDS; init_index = init_index + 1)
      imem[init_index] = NOP;
    $readmemh("firmware/demo.hex", imem);
  end

  always_comb begin
    imem_rdata = NOP;
    if ((imem_addr >= RESET_PC) &&
        ((imem_addr - RESET_PC) < (IMEM_WORDS * 4)))
      imem_rdata = imem[(imem_addr - RESET_PC) >> 2];
  end

  // 64 KiB byte-addressed data window, implemented as 16K x 32-bit words.
  // This is a combinational-read memory because the current core has no
  // ready/valid or wait-state input. Quartus may map it to logic/MLAB rather
  // than block RAM; timing and resource use must be measured for the chosen part.
  always_comb begin
    dmem_rdata = 32'b0;
    if ((dmem_addr >= RESET_PC) &&
        ((dmem_addr - RESET_PC) < (DMEM_WORDS * 4)))
      dmem_rdata = dmem[(dmem_addr - RESET_PC) >> 2];
  end

  always_ff @(posedge clk) begin
    if (reset_n && (dmem_addr >= RESET_PC) &&
        ((dmem_addr - RESET_PC) < (DMEM_WORDS * 4))) begin
      for (lane_index = 0; lane_index < 4; lane_index = lane_index + 1)
        if (dmem_wstrb[lane_index])
          dmem[(dmem_addr - RESET_PC) >> 2][8*lane_index +: 8]
            <= dmem_wdata[8*lane_index +: 8];
    end
  end

  rv32im_zicsr_singlecycle_core #(.RESET_PC(RESET_PC)) u_core (
    .clk(clk),
    .reset_n(reset_n),
    .ext_irq(ext_irq),
    .imem_addr(imem_addr),
    .imem_rdata(imem_rdata),
    .dmem_addr(dmem_addr),
    .dmem_wdata(dmem_wdata),
    .dmem_wstrb(dmem_wstrb),
    .dmem_rdata(dmem_rdata),
    .trap_taken(trap_taken),
    .pc_debug(pc_debug),
    .retire_count_debug(retired_count_debug)
  );

  // A simple observable heartbeat for boards with eight user LEDs.
  assign led = {retired_count_debug[3:0], pc_debug[5:2]};
endmodule
