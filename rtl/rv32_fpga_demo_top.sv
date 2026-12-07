`timescale 1ns/1ps
// Compact, platform-neutral FPGA demonstration system.
// Both memory read ports are combinational to preserve the single-cycle core contract.
module rv32_fpga_demo_top #(
  parameter logic [31:0] RESET_PC = 32'h80000000,
  parameter integer IMEM_WORDS = 64,
  parameter integer DMEM_WORDS = 64
) (
  input logic clk, input logic reset_n, input logic ext_irq, output logic [7:0] led
);
  localparam logic [31:0] NOP = 32'h00000013;
  // Force asynchronous-read arrays into regular logic instead of synchronous M9K.
  (* romstyle = "logic" *) logic [31:0] imem [0:IMEM_WORDS-1];
  (* ramstyle = "logic" *) logic [31:0] dmem [0:DMEM_WORDS-1];
  logic [31:0] imem_addr, imem_rdata, dmem_addr, dmem_wdata, dmem_rdata;
  logic imem_in_range, dmem_in_range, imem_access_fault, dmem_access_fault;
  logic [31:0] pc_debug, retired_count_debug;
  logic [3:0] dmem_wstrb;
  logic trap_taken;
  integer init_index, lane_index;

  (* ASYNC_REG = "TRUE", altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *)
  logic [1:0] reset_release_sync;
  logic core_reset_n;
  assign core_reset_n = reset_release_sync[1];

  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) reset_release_sync <= 2'b00;
    else reset_release_sync <= {reset_release_sync[0], 1'b1};
  end

  initial begin
    for (init_index = 0; init_index < IMEM_WORDS; init_index = init_index + 1)
      imem[init_index] = NOP;
    $readmemh("firmware/demo.hex", imem);
  end

  assign imem_in_range = (imem_addr >= RESET_PC) &&
                         ((imem_addr - RESET_PC) < (IMEM_WORDS * 4));
  assign imem_access_fault = !imem_in_range;
  assign imem_rdata = imem_in_range ? imem[(imem_addr - RESET_PC) >> 2] : NOP;

  // Default data aperture: 64 x 32-bit = 256 bytes. The 64-KiB DII model is separate.
  assign dmem_in_range = (dmem_addr >= RESET_PC) &&
                         ((dmem_addr - RESET_PC) < (DMEM_WORDS * 4));
  assign dmem_access_fault = !dmem_in_range;
  assign dmem_rdata = dmem_in_range ? dmem[(dmem_addr - RESET_PC) >> 2] : 32'b0;

  always_ff @(posedge clk) begin
    if (core_reset_n && dmem_in_range) begin
      for (lane_index = 0; lane_index < 4; lane_index = lane_index + 1)
        if (dmem_wstrb[lane_index])
          dmem[(dmem_addr - RESET_PC) >> 2][8*lane_index +: 8]
            <= dmem_wdata[8*lane_index +: 8];
    end
  end

  rv32im_zicsr_singlecycle_core #(.RESET_PC(RESET_PC)) u_core (
    .clk(clk), .reset_n(core_reset_n), .ext_irq(ext_irq),
    .imem_addr(imem_addr), .imem_rdata(imem_rdata), .imem_access_fault(imem_access_fault),
    .dmem_addr(dmem_addr), .dmem_wdata(dmem_wdata), .dmem_wstrb(dmem_wstrb),
    .dmem_rdata(dmem_rdata), .dmem_access_fault(dmem_access_fault),
    .trap_taken(trap_taken), .pc_debug(pc_debug), .retire_count_debug(retired_count_debug)
  );

  assign led = {retired_count_debug[3:0], pc_debug[5:2]};
endmodule
