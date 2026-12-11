`timescale 1ns/1ps
// Board-neutral single-cycle RV32 + local RAM + MMIO I2C/UART peripherals.
// The CPU core remains unchanged; both serial engines run in independent FSMs.
module rv32_mmio_i2c_demo_top #(
  parameter logic [31:0] RESET_PC = 32'h80000000,
  // Optional separate DMEM aperture for compiler-produced ELF sections.
  // The default preserves every existing demo firmware address.
  parameter logic [31:0] DMEM_BASE = 32'h80000000,
  parameter integer IMEM_WORDS = 128,
  // Number of initialized words in IMEM_INIT_FILE. Keep this distinct from
  // ROM capacity so short firmware images do not trigger $readmemh warnings.
  parameter integer IMEM_INIT_WORDS = 66,
  parameter integer DMEM_WORDS = 64,
  parameter integer CLK_HZ = 50_000_000,
  parameter integer I2C_HZ = 100_000,
  parameter integer I2C_TIMEOUT_CYCLES = 100_000,
  parameter integer UART_BAUD_RATE = 115_200,
  parameter IMEM_INIT_FILE = "firmware/i2c_mmio_demo.hex",
  // Optional separate DMEM preload for initialized data/rodata images.
  parameter DMEM_INIT_FILE = ""
) (
  input  logic        clk,
  input  logic        reset_n,
  input  logic        ext_irq,
  input  logic        scl_in,
  input  logic        sda_in,
  input  logic        uart_rx,
  output logic        uart_tx,
  output logic        scl_drive_low,
  output logic        sda_drive_low,
  output logic [7:0]  led,
  output logic [31:0] pc_debug,
  output logic [31:0] retired_count_debug,
  output logic        trap_debug,
  output logic        i2c_irq_debug,
  output logic        uart_irq_debug,
  output logic        core_irq_debug
);
  localparam logic [31:0] I2C_BASE = 32'h40000000;
  localparam logic [31:0] I2C_LAST_WORD_BASE = 32'h40000020;
  localparam logic [31:0] UART_BASE = 32'h40000100;
  localparam logic [31:0] UART_LAST_WORD_BASE = 32'h40000114;
  localparam logic [31:0] RAM_BASE = DMEM_BASE;
  localparam logic [31:0] NOP = 32'h00000013;

  (* romstyle = "logic" *) logic [31:0] imem [0:IMEM_WORDS-1];
  (* ramstyle = "logic" *) logic [31:0] dmem [0:DMEM_WORDS-1];

  logic [31:0] imem_addr, imem_rdata;
  logic imem_access_fault;
  logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
  logic [3:0] dmem_wstrb;
  logic dmem_access_fault;
  logic ram_select, i2c_select, uart_select;
  logic [31:0] i2c_rdata, uart_rdata;
  logic i2c_irq, uart_irq, core_irq;
  logic trap_taken;
  (* ASYNC_REG = "TRUE", altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *)
  logic [1:0] reset_release_sync;
  logic core_reset_n;
  logic ram_write_reset_n;
  integer init_index, lane_index;
  logic [31:0] pc_debug_internal, retire_count_internal;

  assign core_reset_n = reset_release_sync[1];
  assign pc_debug = pc_debug_internal;
  assign retired_count_debug = retire_count_internal;
  assign trap_debug = trap_taken;
  assign i2c_irq_debug = i2c_irq;
  assign uart_irq_debug = uart_irq;
  assign core_irq_debug = core_irq;
  assign led = {retire_count_internal[3:0], pc_debug_internal[5:2]};

  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) reset_release_sync <= 2'b00;
    else reset_release_sync <= {reset_release_sync[0], 1'b1};
  end

  // Separate synchronous RAM write-enable release avoids using the async
  // core reset net as a synchronous data-path qualifier. It becomes active
  // no earlier than the core's second-stage reset release.
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) ram_write_reset_n <= 1'b0;
    else ram_write_reset_n <= reset_release_sync[0];
  end

  initial begin
    for (init_index = 0; init_index < IMEM_WORDS; init_index = init_index + 1)
      imem[init_index] = NOP;
    for (init_index = 0; init_index < DMEM_WORDS; init_index = init_index + 1)
      dmem[init_index] = 32'b0;
    $readmemh(IMEM_INIT_FILE, imem, 0, IMEM_INIT_WORDS - 1);
    // IMEM and DMEM are physically separate arrays. Preserve zero-init unless
    // a compiler-produced image explicitly supplies a separate data preload.
    if (DMEM_INIT_FILE != "")
      $readmemh(DMEM_INIT_FILE, dmem, 0, DMEM_WORDS - 1);
  end

  assign imem_access_fault = !((imem_addr >= RESET_PC) &&
                               ((imem_addr - RESET_PC) < (IMEM_WORDS * 4)) &&
                               (imem_addr[1:0] == 2'b00));
  assign imem_rdata = imem_access_fault ? NOP : imem[(imem_addr - RESET_PC) >> 2];

  // dmem_addr from the existing core is word-aligned; byte/halfword lane
  // selection and alignment exceptions remain the core's responsibility.
  assign i2c_select = (dmem_addr >= I2C_BASE) &&
                      (dmem_addr <= I2C_LAST_WORD_BASE) &&
                      (dmem_addr[1:0] == 2'b00);
  assign uart_select = (dmem_addr >= UART_BASE) &&
                       (dmem_addr <= UART_LAST_WORD_BASE) &&
                       (dmem_addr[1:0] == 2'b00);
  assign ram_select = (dmem_addr >= RAM_BASE) &&
                      ((dmem_addr - RAM_BASE) < (DMEM_WORDS * 4)) &&
                      (dmem_addr[1:0] == 2'b00);
  assign dmem_access_fault = !(i2c_select || uart_select || ram_select);
  assign dmem_rdata = i2c_select ? i2c_rdata :
                      uart_select ? uart_rdata :
                      ram_select ? dmem[(dmem_addr - RAM_BASE) >> 2] : 32'b0;

  always_ff @(posedge clk) begin
    if (ram_write_reset_n && ram_select) begin
      for (lane_index = 0; lane_index < 4; lane_index = lane_index + 1)
        if (dmem_wstrb[lane_index])
          dmem[(dmem_addr - RAM_BASE) >> 2][8*lane_index +: 8]
            <= dmem_wdata[8*lane_index +: 8];
    end
  end

  // Peripheral IRQs are level/sticky. Combine them with the board IRQ before
  // the core's existing two-flop external-interrupt synchronizer.
  assign core_irq = ext_irq | i2c_irq | uart_irq;

  i2c_master_mmio #(
    .CLK_HZ(CLK_HZ),
    .I2C_HZ(I2C_HZ),
    .TIMEOUT_CYCLES(I2C_TIMEOUT_CYCLES)
  ) u_i2c (
    .clk(clk),
    .reset_n(core_reset_n),
    .mmio_sel(i2c_select),
    .mmio_we(|dmem_wstrb),
    .mmio_addr(dmem_addr[7:0]),
    .mmio_wdata(dmem_wdata),
    .mmio_wstrb(dmem_wstrb),
    .mmio_rdata(i2c_rdata),
    .scl_in(scl_in),
    .sda_in(sda_in),
    .scl_drive_low(scl_drive_low),
    .sda_drive_low(sda_drive_low),
    .irq(i2c_irq)
  );

  uart_mmio #(
    .CLK_HZ(CLK_HZ),
    .BAUD_RATE(UART_BAUD_RATE)
  ) u_uart (
    .clk(clk),
    .reset_n(core_reset_n),
    .mmio_sel(uart_select),
    .mmio_we(|dmem_wstrb),
    .mmio_addr(dmem_addr[7:0]),
    .mmio_wdata(dmem_wdata),
    .mmio_wstrb(dmem_wstrb),
    .mmio_rdata(uart_rdata),
    .uart_rx(uart_rx),
    .uart_tx(uart_tx),
    .irq(uart_irq)
  );

  rv32im_zicsr_singlecycle_core #(.RESET_PC(RESET_PC)) u_core (
    .clk(clk),
    .reset_n(core_reset_n),
    .ext_irq(core_irq),
    .imem_addr(imem_addr),
    .imem_rdata(imem_rdata),
    .imem_access_fault(imem_access_fault),
    .dmem_addr(dmem_addr),
    .dmem_wdata(dmem_wdata),
    .dmem_wstrb(dmem_wstrb),
    .dmem_rdata(dmem_rdata),
    .dmem_access_fault(dmem_access_fault),
    .trap_taken(trap_taken),
    .pc_debug(pc_debug_internal),
    .retire_count_debug(retire_count_internal)
  );
endmodule
