`timescale 1ns/1ps
// Synthesizable 8N1 UART MMIO peripheral.
// Register offsets:
//   0x00 DATA       write=TX byte; read=RX byte (read clears RX_VALID)
//   0x04 STATUS     RO: busy, ready, rx_valid, sticky error/done bits
//   0x08 BAUD_DIV   RW: system-clock cycles per bit (minimum 8)
//   0x0C CTRL       RW: bit0 TX enable, bit1 RX enable
//   0x10 IRQ_EN     RW: bit0 RX, bit1 TX done, bit2 errors/overrun
//   0x14 IRQ_STATUS RX_VALID is level-cleared by DATA read; other causes W1C
// Frame format: 8 data bits, LSB first, no parity, one stop bit.
module uart_mmio #(
  parameter integer CLK_HZ = 50_000_000,
  parameter integer BAUD_RATE = 115_200
) (
  input  logic        clk,
  input  logic        reset_n,
  input  logic        mmio_sel,
  input  logic        mmio_we,
  input  logic [7:0]  mmio_addr,
  input  logic [31:0] mmio_wdata,
  input  logic [3:0]  mmio_wstrb,
  output logic [31:0] mmio_rdata,
  input  logic        uart_rx,
  output logic        uart_tx,
  output logic        irq
);
  localparam integer SAFE_BAUD = (BAUD_RATE > 0) ? BAUD_RATE : 1;
  localparam integer DEFAULT_CLKS_PER_BIT =
      (CLK_HZ + (SAFE_BAUD / 2)) / SAFE_BAUD;
  localparam logic [15:0] RESET_BAUD_DIV =
      (DEFAULT_CLKS_PER_BIT >= 8 && DEFAULT_CLKS_PER_BIT <= 65535)
      ? DEFAULT_CLKS_PER_BIT[15:0] : 16'd434;

  typedef enum logic [1:0] {TX_IDLE, TX_START, TX_DATA, TX_STOP} tx_state_t;
  typedef enum logic [2:0] {RX_IDLE, RX_START, RX_DATA, RX_STOP, RX_RECOVER} rx_state_t;

  tx_state_t tx_state;
  rx_state_t rx_state;
  logic [1:0] ctrl_reg;
  logic [15:0] baud_div_reg, baud_write_value;
  logic [2:0] irq_en_reg;
  logic [7:0] tx_shift, rx_shift, rx_data_reg;
  logic [2:0] tx_bit_index, rx_bit_index;
  logic [31:0] tx_count, rx_count, baud_value;
  logic tx_busy, tx_line;
  (* ASYNC_REG = "TRUE", altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *)
  logic rx_meta, rx_sync;
  logic rx_valid, rx_overrun_sticky, frame_error_sticky;
  logic tx_done_sticky, config_error_sticky, tx_overrun_sticky;
  logic mmio_write, mmio_read_data;

  always_comb begin
    baud_write_value = baud_div_reg;
    if (mmio_wstrb[0]) baud_write_value[7:0] = mmio_wdata[7:0];
    if (mmio_wstrb[1]) baud_write_value[15:8] = mmio_wdata[15:8];
  end

  assign mmio_write = mmio_sel && mmio_we && (|mmio_wstrb);
  assign mmio_read_data = mmio_sel && !mmio_we && (mmio_addr == 8'h00);
  assign baud_value = {16'b0, baud_div_reg};

  always_comb begin
    mmio_rdata = 32'b0;
    if (mmio_sel) begin
      case (mmio_addr)
        8'h00: mmio_rdata = {24'b0, rx_data_reg};
        // STATUS: [0] TX_BUSY, [1] TX_READY, [2] RX_VALID,
        // [3] RX_OVERRUN, [4] FRAME_ERR, [5] TX_DONE,
        // [6] CONFIG_ERR, [7] TX_OVERRUN.
        8'h04: mmio_rdata = {
          24'b0, tx_overrun_sticky, config_error_sticky, tx_done_sticky,
          frame_error_sticky, rx_overrun_sticky, rx_valid, !tx_busy, tx_busy
        };
        8'h08: mmio_rdata = {16'b0, baud_div_reg};
        8'h0C: mmio_rdata = {30'b0, ctrl_reg};
        8'h10: mmio_rdata = {29'b0, irq_en_reg};
        // IRQ_STATUS: [0] RX_VALID (read-to-clear through DATA),
        // [1] TX_DONE, [2] RX_OVERRUN, [3] FRAME_ERR,
        // [4] CONFIG_ERR, [5] TX_OVERRUN.
        8'h14: mmio_rdata = {
          26'b0, tx_overrun_sticky, config_error_sticky,
          frame_error_sticky, rx_overrun_sticky, tx_done_sticky, rx_valid
        };
        default: mmio_rdata = 32'b0;
      endcase
    end
  end

  assign uart_tx = tx_line;
  assign irq =
      (rx_valid && irq_en_reg[0]) ||
      (tx_done_sticky && irq_en_reg[1]) ||
      ((rx_overrun_sticky || frame_error_sticky ||
        config_error_sticky || tx_overrun_sticky) && irq_en_reg[2]);

  // Synchronize asynchronous RX into the local clock domain.
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      rx_meta <= 1'b1;
      rx_sync <= 1'b1;
    end else begin
      rx_meta <= uart_rx;
      rx_sync <= rx_meta;
    end
  end

  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      tx_state <= TX_IDLE;
      rx_state <= RX_IDLE;
      ctrl_reg <= 2'b00;
      baud_div_reg <= RESET_BAUD_DIV;
      irq_en_reg <= 3'b0;
      tx_shift <= 8'b0;
      rx_shift <= 8'b0;
      rx_data_reg <= 8'b0;
      tx_bit_index <= 3'b0;
      rx_bit_index <= 3'b0;
      tx_count <= 32'b0;
      rx_count <= 32'b0;
      tx_busy <= 1'b0;
      tx_line <= 1'b1;
      rx_valid <= 1'b0;
      rx_overrun_sticky <= 1'b0;
      frame_error_sticky <= 1'b0;
      tx_done_sticky <= 1'b0;
      config_error_sticky <= 1'b0;
      tx_overrun_sticky <= 1'b0;
    end else begin
      // MMIO writes. STATUS is read-only; sticky causes clear only via
      // IRQ_STATUS W1C. Reading DATA consumes one unread RX byte.
      if (mmio_write) begin
        case (mmio_addr)
          8'h00: begin
            if (mmio_wstrb[0]) begin
              if (!ctrl_reg[0]) begin
                config_error_sticky <= 1'b1;
              end else if (tx_busy) begin
                tx_overrun_sticky <= 1'b1;
              end else begin
                tx_shift <= mmio_wdata[7:0];
                tx_bit_index <= 3'b0;
                tx_count <= baud_value - 1'b1;
                tx_line <= 1'b0;
                tx_busy <= 1'b1;
                tx_done_sticky <= 1'b0;
                tx_state <= TX_START;
              end
            end
          end
          8'h08: begin
            if (!tx_busy && (rx_state == RX_IDLE) &&
                (mmio_wstrb[1:0] != 2'b00)) begin
              if (baud_write_value >= 16'd8)
                baud_div_reg <= baud_write_value;
              else
                config_error_sticky <= 1'b1;
            end else begin
              config_error_sticky <= 1'b1;
            end
          end
          8'h0C: begin
            if (!tx_busy && (rx_state == RX_IDLE) && mmio_wstrb[0])
              ctrl_reg <= mmio_wdata[1:0];
            else
              config_error_sticky <= 1'b1;
          end
          8'h10: begin
            if (mmio_wstrb[0]) irq_en_reg <= mmio_wdata[2:0];
          end
          8'h14: begin
            if (mmio_wstrb[0]) begin
              if (mmio_wdata[1]) tx_done_sticky <= 1'b0;
              if (mmio_wdata[2]) rx_overrun_sticky <= 1'b0;
              if (mmio_wdata[3]) frame_error_sticky <= 1'b0;
              if (mmio_wdata[4]) config_error_sticky <= 1'b0;
              if (mmio_wdata[5]) tx_overrun_sticky <= 1'b0;
            end
          end
          default: ;
        endcase
        // Upper byte lanes [23:16] and [31:24] are reserved on every
        // register in this 16-bit register map. Diagnose non-zero writes
        // only when the corresponding byte lane is strobed.
        if ((mmio_wstrb[2] && (|mmio_wdata[23:16])) ||
            (mmio_wstrb[3] && (|mmio_wdata[31:24])))
          config_error_sticky <= 1'b1;
      end
      if (mmio_read_data)
        rx_valid <= 1'b0;

      // TX state machine: start=0, eight LSB-first data bits, stop=1.
      if (tx_busy) begin
        if (tx_count != 0) begin
          tx_count <= tx_count - 1'b1;
        end else begin
          case (tx_state)
            TX_START: begin
              tx_line <= tx_shift[0];
              tx_bit_index <= 3'd0;
              tx_count <= baud_value - 1'b1;
              tx_state <= TX_DATA;
            end
            TX_DATA: begin
              if (tx_bit_index == 3'd7) begin
                tx_line <= 1'b1;
                tx_count <= baud_value - 1'b1;
                tx_state <= TX_STOP;
              end else begin
                tx_bit_index <= tx_bit_index + 1'b1;
                tx_line <= tx_shift[tx_bit_index + 1'b1];
                tx_count <= baud_value - 1'b1;
              end
            end
            TX_STOP: begin
              tx_line <= 1'b1;
              tx_busy <= 1'b0;
              tx_done_sticky <= 1'b1;
              tx_state <= TX_IDLE;
            end
            default: begin
              tx_line <= 1'b1;
              tx_busy <= 1'b0;
              tx_state <= TX_IDLE;
              config_error_sticky <= 1'b1;
            end
          endcase
        end
      end

      // RX state machine: midpoint start validation, then midpoint sampling.
      if (!ctrl_reg[1]) begin
        rx_state <= RX_IDLE;
        rx_count <= 32'b0;
      end else begin
        case (rx_state)
          RX_IDLE: begin
            if (!rx_sync) begin
              // Account for the two-flop RX synchronizer and the state
              // machine's detection edge. The minimum divider is eight
              // clocks, so the midpoint offset remains non-negative.
              rx_count <= (baud_value >> 1) - 3;
              rx_state <= RX_START;
            end
          end
          RX_START: begin
            if (rx_count != 0) begin
              rx_count <= rx_count - 1'b1;
            end else if (!rx_sync) begin
              rx_bit_index <= 3'd0;
              rx_count <= baud_value - 1'b1;
              rx_state <= RX_DATA;
            end else begin
              // Reject a short low pulse that is not a valid start bit.
              rx_state <= RX_IDLE;
            end
          end
          RX_DATA: begin
            if (rx_count != 0) begin
              rx_count <= rx_count - 1'b1;
            end else begin
              rx_shift[rx_bit_index] <= rx_sync;
              rx_count <= baud_value - 1'b1;
              if (rx_bit_index == 3'd7)
                rx_state <= RX_STOP;
              else
                rx_bit_index <= rx_bit_index + 1'b1;
            end
          end
          RX_STOP: begin
            if (rx_count != 0) begin
              rx_count <= rx_count - 1'b1;
            end else if (rx_sync) begin
              if (rx_valid && !mmio_read_data) begin
                rx_overrun_sticky <= 1'b1;
              end else begin
                rx_data_reg <= rx_shift;
                rx_valid <= 1'b1;
              end
              rx_state <= RX_IDLE;
            end else begin
              // A low stop bit terminates this frame but may still be low
              // when RX_STOP is sampled. Do not interpret the remainder of
              // that same malformed frame as a new start bit. Wait for the
              // line to return high before re-arming the falling-edge detector.
              frame_error_sticky <= 1'b1;
              rx_state <= RX_RECOVER;
            end
          end
          RX_RECOVER: begin
            if (rx_sync)
              rx_state <= RX_IDLE;
          end
          default: begin
            rx_state <= RX_IDLE;
            config_error_sticky <= 1'b1;
          end
        endcase
      end
    end
  end
endmodule
