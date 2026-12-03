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
  output logic [7:0] led
);
  localparam logic [31:0] NOP = 32'h00000013;
  logic [31:0] imem [0:IMEM_WORDS-1];
  logic [31:0] dmem [0:DMEM_WORDS-1];
  logic [31:0] imem_addr, imem_rdata;
  logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
  logic imem_in_range, dmem_in_range;
  logic imem_access_fault, dmem_access_fault;
  // Internal observability signals; intentionally not exposed as FPGA pins.
  logic [31:0] pc_debug, retired_count_debug;
  logic [3:0] dmem_wstrb;
  logic trap_taken;
  integer init_index;
  integer lane_index;

  // Assert reset asynchronously, but release it synchronously to clk.
  // This avoids recovery/removal violations when a board reset switch is
  // deasserted between clock edges.
  (* ASYNC_REG = "TRUE", altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *)
  logic [1:0] reset_release_sync;
  logic core_reset_n;
  assign core_reset_n = reset_release_sync[1];

  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n)
      reset_release_sync <= 2'b00;
    else
      reset_release_sync <= {reset_release_sync[0], 1'b1};
  end

  // Firmware is loaded from a Quartus-compatible HEX file. The unused ROM
  // words are initialized to ADDI x0,x0,0 (NOP).
  initial begin
    for (init_index = 0; init_index < IMEM_WORDS; init_index = init_index + 1)
      imem[init_index] = NOP;
    $readmemh("firmware/demo.hex", imem);
  end

  assign imem_in_range = (imem_addr >= RESET_PC) &&
                         ((imem_addr - RESET_PC) < (IMEM_WORDS * 4));
  assign imem_access_fault = !imem_in_range;
  assign imem_rdata = imem_in_range
      ? imem[(imem_addr - RESET_PC) >> 2] : NOP;

  // 64 KiB byte-addressed data window, implemented as 16K x 32-bit words.
  // This is a combinational-read memory because the current core has no
  // ready/valid or wait-state input. Quartus may map it to logic/MLAB rather
  // than block RAM; timing and resource use must be measured for the chosen part.
  assign dmem_in_range = (dmem_addr >= RESET_PC) &&
                         ((dmem_addr - RESET_PC) < (DMEM_WORDS * 4));
  assign dmem_access_fault = !dmem_in_range;
  assign dmem_rdata = dmem_in_range
      ? dmem[(dmem_addr - RESET_PC) >> 2] : 32'b0;

  always_ff @(posedge clk) begin
    if (core_reset_n && dmem_in_range) begin
      for (lane_index = 0; lane_index < 4; lane_index = lane_index + 1)
        if (dmem_wstrb[lane_index])
          dmem[(dmem_addr - RESET_PC) >> 2][8*lane_index +: 8]
            <= dmem_wdata[8*lane_index +: 8];
    end
  end

  rv32im_zicsr_singlecycle_core #(.RESET_PC(RESET_PC)) u_core (
    .clk(clk),
    .reset_n(core_reset_n),
    .ext_irq(ext_irq),
    .imem_addr(imem_addr),
    .imem_rdata(imem_rdata),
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

  // Board-facing indicators: low retirement-count bits and low PC word index.
  // These are diagnostic state indicators, not a frequency-calibrated heartbeat.
  assign led = {retired_count_debug[3:0], pc_debug[5:2]};
endmodule
