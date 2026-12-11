`timescale 1ns/1ps

module tb_irq_source_concurrency;
  localparam logic [31:0] ISR_PC = 32'h80000200;
  localparam logic [31:0] RESUME_PC = 32'h80000108;
  localparam integer CLKS_PER_BIT = 16;

  logic clk = 1'b0;
  logic reset_n = 1'b0;
  logic ext_irq = 1'b0;
  logic uart_rx = 1'b1;
  logic scl_drive_low, sda_drive_low;
  logic [7:0] led;
  logic [31:0] pc_debug, retired_count_debug;
  logic trap_debug, i2c_irq_debug, uart_irq_debug, core_irq_debug;
  wire uart_tx;
  wire sensor_sda_drive_low;
  logic sensor_done;
  integer trap_count = 0;
  // Ideal external pull-ups for the open-drain sensor bus model.
  wire scl;
  wire sda;

  assign scl = scl_drive_low ? 1'b0 : 1'b1;
  assign sda = (sda_drive_low || sensor_sda_drive_low) ? 1'b0 : 1'b1;
  always #10 clk = ~clk;
  always @(posedge clk)
    if (reset_n && trap_debug) trap_count = trap_count + 1;

  rv32_mmio_i2c_demo_top #(
    .RESET_PC(32'h80000000),
    .IMEM_WORDS(256),
    .IMEM_INIT_WORDS(256),
    .DMEM_WORDS(64),
    .CLK_HZ(50_000_000),
    .I2C_HZ(1_000_000),
    .I2C_TIMEOUT_CYCLES(10_000),
    .IMEM_INIT_FILE("firmware/irq_concurrency_demo.hex")
  ) dut (
    .clk(clk), .reset_n(reset_n), .ext_irq(ext_irq),
    .scl_in(scl), .sda_in(sda), .uart_rx(uart_rx), .uart_tx(uart_tx),
    .scl_drive_low(scl_drive_low), .sda_drive_low(sda_drive_low),
    .led(led), .pc_debug(pc_debug), .retired_count_debug(retired_count_debug),
    .trap_debug(trap_debug), .i2c_irq_debug(i2c_irq_debug),
    .uart_irq_debug(uart_irq_debug), .core_irq_debug(core_irq_debug)
  );

  i2c_sensor_register_bfm u_sensor (
    .scl(scl), .sda(sda), .sda_drive_low(sensor_sda_drive_low), .done(sensor_done)
  );

  task automatic host_send_rx(input logic [7:0] payload);
    integer bit_index;
    begin
      @(negedge clk);
      uart_rx = 1'b0;
      repeat (CLKS_PER_BIT) @(negedge clk);
      for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1) begin
        uart_rx = payload[bit_index];
        repeat (CLKS_PER_BIT) @(negedge clk);
      end
      uart_rx = 1'b1;
      repeat (2 * CLKS_PER_BIT) @(negedge clk);
    end
  endtask

  initial begin
    $dumpfile("build/irq_source_concurrency.vcd");
    $dumpvars(0, tb_irq_source_concurrency);

    repeat (5) @(posedge clk);
    reset_n = 1'b1;

    wait (sensor_done === 1'b1);
    wait (dut.u_core.x[5] === 32'h0000005A);
    wait (dut.u_i2c.done_status === 1'b1);
    ext_irq = 1'b1;

    wait ((dut.u_uart.ctrl_reg === 2'b10) &&
          (dut.u_uart.irq_en_reg[0] === 1'b1));
    // Run the host serial frame and interrupt monitor concurrently. The
    // monitor must catch RX IRQ as soon as RX_VALID rises, before firmware
    // finishes polling, enables MIE and enters the handler.
    fork
      host_send_rx(8'hC9);
      begin
        wait ((ext_irq === 1'b1) &&
              (i2c_irq_debug === 1'b1) &&
              (uart_irq_debug === 1'b1) &&
              (dut.u_core.ext_irq_sync === 1'b1));
        #1;
        if (dut.u_core.mstatus[3] !== 1'b0)
          $fatal(1, "Global MIE enabled before all three interrupt sources were pending");

        wait (trap_debug === 1'b1);
        @(posedge clk);
        #1;
        ext_irq = 1'b0;

        wait (pc_debug === ISR_PC);
        // Clear I2C DONE first; UART RX must remain pending.
        wait (i2c_irq_debug === 1'b0);
        #1;
        if (uart_irq_debug !== 1'b1 || core_irq_debug !== 1'b1)
          $fatal(1, "Clearing I2C DONE incorrectly removed pending UART RX IRQ");

        // DATA is read after STATUS, and clears RX_VALID.
        wait (uart_irq_debug === 1'b0);
        #1;
        if (core_irq_debug !== 1'b0)
          $fatal(1, "Combined MEIP level stayed asserted after both peripheral sources cleared");

        wait (pc_debug === RESUME_PC);
      end
    join
    repeat (12) @(posedge clk);
    #1;

    if (trap_count != 1)
      $fatal(1, "Expected exactly one combined Machine trap, observed %0d", trap_count);
    if (dut.u_core.mcause !== 32'h8000000B)
      $fatal(1, "Wrong combined MEIP cause: %08h", dut.u_core.mcause);
    if (dut.u_core.mepc !== RESUME_PC)
      $fatal(1, "Wrong interrupted PC: expected %08h got %08h", RESUME_PC, dut.u_core.mepc);
    if (dut.u_core.mstatus[3] !== 1'b1 || dut.u_core.mstatus[7] !== 1'b1)
      $fatal(1, "MRET did not restore MIE/MPIE state");
    if (dut.u_core.x[5] !== 32'h0000005A)
      $fatal(1, "CPU I2C sensor read changed: x5=%08h", dut.u_core.x[5]);
    if (dut.dmem[0] !== 32'h000000C9)
      $fatal(1, "UART ISR stored wrong byte: RAM[0]=%08h", dut.dmem[0]);
    if (dut.dmem[1][2] !== 1'b1)
      $fatal(1, "UART ISR STATUS snapshot missed RX_VALID: RAM[1]=%08h", dut.dmem[1]);
    if (dut.u_uart.rx_valid !== 1'b0 || uart_irq_debug !== 1'b0)
      $fatal(1, "UART DATA read-to-clear did not deassert RX IRQ");
    if (dut.u_uart.frame_error_sticky !== 1'b0 ||
        dut.u_uart.rx_overrun_sticky !== 1'b0)
      $fatal(1, "UART frame produced unexpected framing or overrun error");
    if (dut.u_i2c.done_status !== 1'b0 || i2c_irq_debug !== 1'b0)
      $fatal(1, "I2C DONE W1C did not clear I2C IRQ");
    if (core_irq_debug !== 1'b0 || dut.u_core.ext_irq_sync !== 1'b0)
      $fatal(1, "Combined external interrupt path did not return inactive");
    if (uart_tx !== 1'b1 || scl !== 1'b1 || sda !== 1'b1)
      $fatal(1, "Unused UART TX or stopped I2C bus is not idle/released");

    $display("PASS: simultaneous external, I2C DONE and UART RX Machine-mode interrupt service; STATUS/DATA, W1C/read-clear, MRET, no level loss or retrap");
    $finish;
  end

  initial begin
    #20_000_000;
    $fatal(1, "IRQ concurrency regression timeout pc=%08h retired=%0d traps=%0d I2C=%b UART=%b MEIP=%b",
           pc_debug, retired_count_debug, trap_count,
           i2c_irq_debug, uart_irq_debug, core_irq_debug);
  end
endmodule
