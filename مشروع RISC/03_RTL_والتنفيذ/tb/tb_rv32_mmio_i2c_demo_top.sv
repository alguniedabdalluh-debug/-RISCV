`timescale 1ns/1ps

module tb_rv32_mmio_i2c_demo_top;
  logic clk = 1'b0;
  logic reset_n = 1'b0;
  logic ext_irq = 1'b0;
  logic scl_drive_low, sda_drive_low;
  logic [7:0] led;
  logic [31:0] pc_debug, retired_count_debug;
  logic trap_debug, i2c_irq_debug, uart_irq_debug, core_irq_debug;
  logic uart_rx = 1'b1;
  wire uart_tx;
  wire sensor_sda_drive_low;
  logic sensor_done;
  // Ideal external pull-ups: the controller and sensor only pull LOW.
  wire scl;
  wire sda;
  integer trap_count = 0;

  assign scl = scl_drive_low ? 1'b0 : 1'b1;
  assign sda = (sda_drive_low || sensor_sda_drive_low) ? 1'b0 : 1'b1;
  always #10 clk = ~clk;
  always @(posedge clk) if (reset_n && trap_debug) trap_count = trap_count + 1;

  rv32_mmio_i2c_demo_top #(
    .RESET_PC(32'h80000000),
    .IMEM_WORDS(128),
    .DMEM_WORDS(64),
    .CLK_HZ(50_000_000),
    .I2C_HZ(100_000),
    .I2C_TIMEOUT_CYCLES(10_000),
    .IMEM_INIT_FILE("firmware/i2c_mmio_demo.hex")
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

  initial begin
    $dumpfile("build/rv32_mmio_i2c_demo.vcd");
    $dumpvars(0, tb_rv32_mmio_i2c_demo_top);
    repeat (5) @(posedge clk);
    reset_n = 1'b1;

    wait(sensor_done === 1'b1);
    $display("INFO CPU/I2C: sensor transaction complete, x5=%08h", dut.u_core.x[5]);
    wait(trap_count == 1);
    repeat (12) @(posedge clk);
    $display("INFO CPU/I2C: trap_count=%0d mcause=%08h pc=%08h", trap_count, dut.u_core.mcause, pc_debug);

    if (dut.u_core.x[5] !== 32'h0000005A)
      $fatal(1, "CPU did not load sensor register 0x02: x5=%08h", dut.u_core.x[5]);
    if (dut.u_core.mcause !== 32'h8000000B)
      $fatal(1, "Expected MEIP trap cause 8000000B, got %08h", dut.u_core.mcause);
    if (dut.u_core.mstatus[3] !== 1'b1)
      $fatal(1, "MRET did not restore global MIE");
    if (dut.u_core.ext_irq_sync !== 1'b0)
      $fatal(1, "Core synchronized IRQ input did not deassert after W1C");
    if (i2c_irq_debug !== 1'b0 || uart_irq_debug !== 1'b0 || core_irq_debug !== 1'b0)
      $fatal(1, "Sticky peripheral IRQ was not cleared by the ISR");
    if (trap_count != 1)
      $fatal(1, "Expected exactly one peripheral interrupt, observed %0d", trap_count);
    if (dut.u_i2c.bus_active !== 1'b0)
      $fatal(1, "I2C bus remained active after firmware STOP");
    if (scl !== 1'b1 || sda !== 1'b1)
      $fatal(1, "Open-drain bus was not released after STOP");
    if (uart_tx !== 1'b1)
      $fatal(1, "Unused UART TX output did not remain at idle-high");

    $display("PASS RV32 MMIO/I2C integration: CPU firmware, 7-bit sensor address, register pointer, repeated START, RXDATA, peripheral IRQ, ISR W1C and MRET");
    $finish;
  end

  initial begin
    #20_000_000;
    $fatal(1, "Global RV32 MMIO/I2C integration timeout pc=%08h retire=%0d traps=%0d", pc_debug, retired_count_debug, trap_count);
  end
endmodule
