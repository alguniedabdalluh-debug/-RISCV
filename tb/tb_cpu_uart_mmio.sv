`timescale 1ns/1ps

module tb_cpu_uart_mmio;
  localparam integer CLKS_PER_BIT = 16;

  logic clk = 1'b0;
  logic reset_n = 1'b0;
  logic ext_irq = 1'b0;
  logic scl_in = 1'b1;
  logic sda_in = 1'b1;
  logic uart_rx = 1'b1;
  wire uart_tx;
  wire scl_drive_low;
  wire sda_drive_low;
  wire [7:0] led;
  wire [31:0] pc_debug;
  wire [31:0] retired_count_debug;
  wire trap_debug;
  wire i2c_irq_debug;
  wire uart_irq_debug;
  wire core_irq_debug;

  logic [7:0] tx_observed = 8'h00;
  integer trap_count = 0;
  integer bit_index;

  always #5 clk = ~clk;

  always @(posedge clk) begin
    if (reset_n && trap_debug)
      trap_count = trap_count + 1;
  end

  rv32_mmio_i2c_demo_top #(
    .RESET_PC(32'h80000000),
    .IMEM_WORDS(128),
    .IMEM_INIT_WORDS(26),
    .DMEM_WORDS(64),
    .CLK_HZ(50_000_000),
    .I2C_HZ(100_000),
    .I2C_TIMEOUT_CYCLES(1_000),
    .UART_BAUD_RATE(115_200),
    .IMEM_INIT_FILE("firmware/uart_mmio_demo.hex")
  ) dut (
    .clk(clk),
    .reset_n(reset_n),
    .ext_irq(ext_irq),
    .scl_in(scl_in),
    .sda_in(sda_in),
    .uart_rx(uart_rx),
    .uart_tx(uart_tx),
    .scl_drive_low(scl_drive_low),
    .sda_drive_low(sda_drive_low),
    .led(led),
    .pc_debug(pc_debug),
    .retired_count_debug(retired_count_debug),
    .trap_debug(trap_debug),
    .i2c_irq_debug(i2c_irq_debug),
    .uart_irq_debug(uart_irq_debug),
    .core_irq_debug(core_irq_debug)
  );

  task automatic host_receive_tx(output logic [7:0] payload);
    integer b;
    begin
      // The task starts before firmware launches TX and synchronizes on the
      // falling edge of the actual top-level UART TX pin.
      @(negedge uart_tx);
      repeat ((3 * CLKS_PER_BIT) / 2) @(posedge clk);
      payload[0] = uart_tx;
      for (b = 1; b < 8; b = b + 1) begin
        repeat (CLKS_PER_BIT) @(posedge clk);
        payload[b] = uart_tx;
      end
      repeat (CLKS_PER_BIT) @(posedge clk);
      if (uart_tx !== 1'b1)
        $fatal(1, "Host BFM observed invalid UART stop bit");
    end
  endtask

  task automatic host_send_rx(input logic [7:0] payload);
    begin
      // Same cycle-accurate stimulus convention used by the UART unit test.
      @(negedge clk);
      uart_rx = 1'b0;
      repeat (CLKS_PER_BIT) @(negedge clk);
      for (integer b = 0; b < 8; b = b + 1) begin
        uart_rx = payload[b];
        repeat (CLKS_PER_BIT) @(negedge clk);
      end
      uart_rx = 1'b1;
      repeat (CLKS_PER_BIT) @(negedge clk);
      repeat (CLKS_PER_BIT) @(negedge clk);
    end
  endtask

  initial begin
    $dumpfile("build/cpu_uart_mmio.vcd");
    $dumpvars(0, tb_cpu_uart_mmio);

    repeat (5) @(posedge clk);
    reset_n = 1'b1;

    fork
      begin
        host_receive_tx(tx_observed);
      end
      begin
        wait (dut.u_uart.ctrl_reg === 2'b11);
        wait (dut.u_uart.tx_done_sticky === 1'b1);
        repeat (4) @(negedge clk);
        host_send_rx(8'h3C);
      end
    join

    wait ((dut.dmem[1] === 32'h00000001) ||
          (dut.dmem[1] === 32'h00000002));
    repeat (3) @(posedge clk);

    if (tx_observed !== 8'hA5)
      $fatal(1, "CPU UART TX mismatch: expected A5, observed %02h", tx_observed);
    if (dut.dmem[0] !== 32'h0000003C)
      $fatal(1, "CPU did not store received RX byte: RAM[0]=%08h", dut.dmem[0]);
    if (dut.dmem[1] !== 32'h00000001)
      $fatal(1, "CPU firmware reported FAIL marker: RAM[1]=%08h", dut.dmem[1]);
    if (dut.u_core.x[6] !== 32'h0000003C ||
        dut.u_core.x[7] !== 32'h0000003C)
      $fatal(1, "CPU register result mismatch: x6=%08h x7=%08h",
             dut.u_core.x[6], dut.u_core.x[7]);
    if (dut.u_uart.baud_div_reg !== 16'd16 ||
        dut.u_uart.ctrl_reg !== 2'b11)
      $fatal(1, "CPU did not configure UART as expected");
    if (dut.u_uart.rx_valid !== 1'b0)
      $fatal(1, "CPU DATA read did not clear RX_VALID");
    if (dut.u_uart.config_error_sticky !== 1'b0 ||
        dut.u_uart.frame_error_sticky !== 1'b0 ||
        dut.u_uart.rx_overrun_sticky !== 1'b0 ||
        dut.u_uart.tx_overrun_sticky !== 1'b0)
      $fatal(1, "UART reported an unexpected configuration/frame/overrun error");
    if (uart_irq_debug !== 1'b0 || core_irq_debug !== 1'b0)
      $fatal(1, "UART IRQ unexpectedly asserted while IRQ_EN is zero");
    if (trap_count != 0)
      $fatal(1, "Unexpected CPU trap during UART polling test: %0d", trap_count);

    $display("PASS CPU UART MMIO: firmware configured BAUD/CTRL, transmitted A5, received 3C through DATA polling, verified RX read-to-clear and stored the result in RAM");
    $finish;
  end

  initial begin
    #1_000_000;
    $fatal(1, "CPU UART MMIO integration timeout pc=%08h retired=%0d tx=%02h rxvalid=%b",
           pc_debug, retired_count_debug, tx_observed, dut.u_uart.rx_valid);
  end
endmodule
