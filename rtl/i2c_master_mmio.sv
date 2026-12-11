`timescale 1ns/1ps
// Memory-mapped open-drain I2C master.
// Register map offsets: CTRL 00, STATUS 04, TXDATA 08, RXDATA 0C,
// CLKDIV 10, TARGET 14, CMD 18, IRQ_EN 1C, IRQ_STATUS 20.
// CMD[2:0]: 1 START/repeated-START, 2 STOP, 3 WRITE TXDATA, 4 READ,
// 5 WRITE TARGET address byte (write bit), 6 WRITE TARGET address byte (read bit).
// CMD[8] selects ACK (1) or NACK (0) after a READ byte.
module i2c_master_mmio #(
  parameter integer CLK_HZ = 50_000_000,
  parameter integer I2C_HZ = 100_000,
  parameter integer TIMEOUT_CYCLES = 100_000
) (
  input  logic        clk,
  input  logic        reset_n,
  input  logic        mmio_sel,
  input  logic        mmio_we,
  input  logic [7:0]  mmio_addr,
  input  logic [31:0] mmio_wdata,
  input  logic [3:0]  mmio_wstrb,
  output logic [31:0] mmio_rdata,
  input  logic        scl_in,
  input  logic        sda_in,
  output logic        scl_drive_low,
  output logic        sda_drive_low,
  output logic        irq
);
  // The divider counter advances while divider_count < clkdiv_reg, so each
  // half-period is (CLKDIV + 1) system-clock cycles. Use ceiling division:
  // floor division can make a non-integral target frequency run too fast.
  localparam integer SAFE_I2C_HZ = (I2C_HZ > 0) ? I2C_HZ : 1;
  localparam integer HALF_PERIOD_CYCLES =
      (CLK_HZ + (2 * SAFE_I2C_HZ) - 1) / (2 * SAFE_I2C_HZ);
  localparam integer DEFAULT_DIVIDER =
      (HALF_PERIOD_CYCLES > 2) ? (HALF_PERIOD_CYCLES - 1) : 1;

  typedef enum logic [4:0] {
    ST_IDLE, ST_ACTIVE_IDLE,
    ST_START_WAIT, ST_START_SDA, ST_START_SCL,
    ST_RESTART_RELEASE_SDA, ST_RESTART_WAIT_HIGH, ST_RESTART_SDA,
    ST_STOP_LOW, ST_STOP_WAIT_HIGH, ST_STOP_RELEASE,
    ST_WRITE_LOW, ST_WRITE_HIGH, ST_WRITE_ACK_LOW, ST_WRITE_ACK_HIGH, ST_WRITE_END,
    ST_READ_LOW, ST_READ_HIGH, ST_READ_ACK_LOW, ST_READ_ACK_HIGH, ST_READ_END
  } state_t;

  state_t state;
  logic [31:0] ctrl_reg, clkdiv_reg, target_reg, irq_en_reg;
  logic [7:0] tx_reg, rx_reg;
  logic [31:0] last_cmd_reg;
  logic [7:0] tx_shift, rx_shift;
  logic [3:0] bit_count;
  logic [31:0] divider_count, timeout_count;
  logic [31:0] clkdiv_write_value;
  logic busy, done_status, nack_status, timeout_status, cmd_err_status;
  logic bus_active, ack_after_read;
  logic mmio_write;
  logic wait_for_scl, wait_for_sda_high;
  (* ASYNC_REG = "TRUE", altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED" *)
  logic scl_meta, scl_sync, sda_meta, sda_sync;

  // Three consecutive samples at 50 MHz suppress 40 ns glitches (60 ns
  // qualification window), meeting the Fast-mode/Fast-mode Plus 50 ns tSP
  // input-filter requirement. Scale the sample count for faster system clocks.
  localparam integer INPUT_FILTER_CYCLES =
      (CLK_HZ >= 40_000_000) ? ((CLK_HZ + 19_999_999) / 20_000_000) : 2;
  localparam integer INPUT_FILTER_COUNT_WIDTH = $clog2(INPUT_FILTER_CYCLES + 1);
  localparam logic [INPUT_FILTER_COUNT_WIDTH-1:0] INPUT_FILTER_TERMINAL_COUNT =
      INPUT_FILTER_COUNT_WIDTH'(INPUT_FILTER_CYCLES - 1);
  logic [INPUT_FILTER_COUNT_WIDTH-1:0] scl_filter_count, sda_filter_count;
  logic scl_filter_candidate, sda_filter_candidate;
  logic scl_filtered, sda_filtered;

  function automatic [31:0] merge_bytes(
    input logic [31:0] old_value,
    input logic [31:0] new_value,
    input logic [3:0]  byte_enable
  );
    integer n;
    begin
      merge_bytes = old_value;
      for (n = 0; n < 4; n = n + 1)
        if (byte_enable[n])
          merge_bytes[n*8 +: 8] = new_value[n*8 +: 8];
    end
  endfunction

  // Asynchronous pad inputs are synchronized before they influence the FSM.
  // Board-level pull-ups and open-drain I/O cells remain a top-level concern.
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      scl_meta <= 1'b1;
      scl_sync <= 1'b1;
      sda_meta <= 1'b1;
      sda_sync <= 1'b1;
    end else begin
      scl_meta <= scl_in;
      scl_sync <= scl_meta;
      sda_meta <= sda_in;
      sda_sync <= sda_meta;
    end
  end
  
  // Require INPUT_FILTER_CYCLES consecutive synchronized samples before
  // changing the qualified bus level. Short spikes never reach the FSM.
  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      scl_filter_count <= '0;
      sda_filter_count <= '0;
      scl_filter_candidate <= 1'b1;
      sda_filter_candidate <= 1'b1;
      scl_filtered <= 1'b1;
      sda_filtered <= 1'b1;
    end else begin
      if (scl_sync == scl_filtered) begin
        scl_filter_candidate <= scl_sync;
        scl_filter_count <= '0;
      end else if (scl_sync != scl_filter_candidate) begin
        scl_filter_candidate <= scl_sync;
        scl_filter_count <= 1;
      end else if (scl_filter_count >= INPUT_FILTER_TERMINAL_COUNT) begin
        scl_filtered <= scl_filter_candidate;
        scl_filter_count <= '0;
      end else begin
        scl_filter_count <= scl_filter_count + 1'b1;
      end

      if (sda_sync == sda_filtered) begin
        sda_filter_candidate <= sda_sync;
        sda_filter_count <= '0;
      end else if (sda_sync != sda_filter_candidate) begin
        sda_filter_candidate <= sda_sync;
        sda_filter_count <= 1;
      end else if (sda_filter_count >= INPUT_FILTER_TERMINAL_COUNT) begin
        sda_filtered <= sda_filter_candidate;
        sda_filter_count <= '0;
      end else begin
        sda_filter_count <= sda_filter_count + 1'b1;
      end
    end
  end

  assign mmio_write = mmio_sel && mmio_we && (|mmio_wstrb);
  assign clkdiv_write_value = merge_bytes(clkdiv_reg, mmio_wdata, mmio_wstrb) & 32'h0000FFFF;

  // Both a fresh START and a repeated START require SDA to be released HIGH
  // while SCL is HIGH before the controller creates the falling SDA edge.
  assign wait_for_sda_high =
      (state == ST_START_WAIT) ||
      (state == ST_RESTART_WAIT_HIGH) ||
      (state == ST_STOP_RELEASE);
  assign wait_for_scl =
      (state == ST_START_WAIT) ||
      (state == ST_START_SDA) ||
      (state == ST_RESTART_WAIT_HIGH) ||
      (state == ST_RESTART_SDA) ||
      (state == ST_STOP_WAIT_HIGH) ||
      (state == ST_STOP_RELEASE) ||
      (state == ST_WRITE_HIGH) ||
      (state == ST_WRITE_ACK_HIGH) ||
      (state == ST_READ_HIGH) ||
      (state == ST_READ_ACK_HIGH);

  always_comb begin
    mmio_rdata = 32'b0;
    if (mmio_sel) begin
      case (mmio_addr)
        8'h00: mmio_rdata = ctrl_reg;
        8'h04: mmio_rdata = {26'b0, bus_active, cmd_err_status, timeout_status, nack_status, done_status, busy};
        8'h08: mmio_rdata = {24'b0, tx_reg};
        8'h0C: mmio_rdata = {24'b0, rx_reg};
        8'h10: mmio_rdata = {16'b0, clkdiv_reg[15:0]};
        8'h14: mmio_rdata = {25'b0, target_reg[6:0]};
        8'h18: mmio_rdata = last_cmd_reg & 32'h00000107;
        8'h1C: mmio_rdata = irq_en_reg & 32'h0000000F;
        8'h20: mmio_rdata = {27'b0, cmd_err_status, timeout_status, nack_status, done_status, irq};
        default: mmio_rdata = 32'b0;
      endcase
    end
  end

  always_comb begin
    scl_drive_low = 1'b0;
    sda_drive_low = 1'b0;
    case (state)
      ST_START_SDA: begin
        scl_drive_low = 1'b0;
        sda_drive_low = 1'b1;
      end
      ST_START_SCL: begin
        scl_drive_low = 1'b1;
        sda_drive_low = 1'b1;
      end
      ST_RESTART_RELEASE_SDA: begin
        scl_drive_low = 1'b1;
        sda_drive_low = 1'b0;
      end
      ST_RESTART_WAIT_HIGH: begin
        scl_drive_low = 1'b0;
        sda_drive_low = 1'b0;
      end
      ST_RESTART_SDA: begin
        scl_drive_low = 1'b0;
        sda_drive_low = 1'b1;
      end
      ST_STOP_LOW: begin
        scl_drive_low = 1'b1;
        sda_drive_low = 1'b1;
      end
      ST_STOP_WAIT_HIGH: begin
        scl_drive_low = 1'b0;
        sda_drive_low = 1'b1;
      end
      ST_STOP_RELEASE: begin
        scl_drive_low = 1'b0;
        sda_drive_low = 1'b0;
      end
      ST_WRITE_LOW, ST_WRITE_HIGH: begin
        scl_drive_low = (state == ST_WRITE_LOW);
        sda_drive_low = ~tx_shift[7];
      end
      ST_WRITE_ACK_LOW: begin
        scl_drive_low = 1'b1;
        sda_drive_low = 1'b0;
      end
      ST_WRITE_ACK_HIGH: begin
        scl_drive_low = 1'b0;
        sda_drive_low = 1'b0;
      end
      ST_WRITE_END: begin
        scl_drive_low = 1'b1;
        sda_drive_low = 1'b0;
      end
      ST_READ_LOW, ST_READ_HIGH: begin
        scl_drive_low = (state == ST_READ_LOW);
        sda_drive_low = 1'b0;
      end
      ST_READ_ACK_LOW, ST_READ_ACK_HIGH: begin
        scl_drive_low = (state == ST_READ_ACK_LOW);
        sda_drive_low = ack_after_read;
      end
      ST_READ_END: begin
        scl_drive_low = 1'b1;
        sda_drive_low = 1'b0;
      end
      // A completed START keeps the bus owned: SCL remains LOW and SDA is
      // released while software queues the next byte or repeated START.
      ST_ACTIVE_IDLE: begin
        scl_drive_low = 1'b1;
        sda_drive_low = 1'b0;
      end
      default: begin
        // Once a START has completed, retain SCL low between commands.
        // Releasing SDA while SCL is low is not a STOP condition.
        scl_drive_low = (state == ST_IDLE) && bus_active;
        sda_drive_low = 1'b0;
      end
    endcase
  end

  always_comb begin
    irq = (done_status && irq_en_reg[0]) ||
          (nack_status && irq_en_reg[1]) ||
          (timeout_status && irq_en_reg[2]) ||
          (cmd_err_status && irq_en_reg[3]);
  end

  always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      state          <= ST_IDLE;
      ctrl_reg       <= 32'b0;
      tx_reg         <= 8'b0;
      rx_reg         <= 8'b0;
      clkdiv_reg     <= DEFAULT_DIVIDER;
      target_reg     <= 32'b0;
      irq_en_reg     <= 32'b0;
      last_cmd_reg   <= 32'b0;
      tx_shift       <= 8'b0;
      rx_shift       <= 8'b0;
      bit_count      <= 4'b0;
      divider_count  <= 32'b0;
      timeout_count  <= 32'b0;
      busy           <= 1'b0;
      done_status    <= 1'b0;
      nack_status    <= 1'b0;
      timeout_status <= 1'b0;
      cmd_err_status <= 1'b0;
      bus_active     <= 1'b0;
      ack_after_read <= 1'b0;
    end else begin
      // MMIO programming path.
      if (mmio_write) begin
        case (mmio_addr)
          8'h00: begin
            if ((state == ST_IDLE) && !busy && !bus_active)
              ctrl_reg <= merge_bytes(ctrl_reg, mmio_wdata, mmio_wstrb) & 32'h00000001;
            else
              cmd_err_status <= 1'b1;
          end
          8'h08: begin
            // TXDATA may be preloaded in IDLE or updated between bytes in
            // ACTIVE_IDLE, but never while a byte command is in flight.
            if (!busy) begin
              if (mmio_wstrb[0])
                tx_reg <= mmio_wdata[7:0];
              // A non-selected byte lane is an ignored write, not an error.
            end else begin
              cmd_err_status <= 1'b1;
            end
          end
          8'h10: begin
            if ((state == ST_IDLE) && !busy && !bus_active && (clkdiv_write_value[15:0] != 16'b0))
              clkdiv_reg <= clkdiv_write_value;
            else
              cmd_err_status <= 1'b1;
          end
          8'h14: begin
            if ((state == ST_IDLE) && !busy && !bus_active)
              target_reg <= merge_bytes(target_reg, mmio_wdata, mmio_wstrb) & 32'h0000007F;
            else
              cmd_err_status <= 1'b1;
          end
          8'h1C: irq_en_reg <= merge_bytes(irq_en_reg, mmio_wdata, mmio_wstrb) & 32'h0000000F;
          8'h04, 8'h20: begin
            if (mmio_wstrb[0]) begin
              if (mmio_wdata[1]) done_status <= 1'b0;
              if (mmio_wdata[2]) nack_status <= 1'b0;
              if (mmio_wdata[3]) timeout_status <= 1'b0;
              if (mmio_wdata[4]) cmd_err_status <= 1'b0;
            end
          end
          default: ;
        endcase
        // A second command cannot pre-empt an active byte or bus phase.
        if ((mmio_addr == 8'h18) && mmio_wstrb[0] && busy)
          cmd_err_status <= 1'b1;
      end

      if ((state == ST_IDLE) || (state == ST_ACTIVE_IDLE)) begin
        divider_count <= 32'b0;
        timeout_count <= 32'b0;
        if (mmio_write && (mmio_addr == 8'h18) && mmio_wstrb[0] && !busy) begin
          if (ctrl_reg[0]) begin
            last_cmd_reg   <= mmio_wdata & 32'h00000107;
            busy           <= 1'b1;
            done_status    <= 1'b0;
            nack_status    <= 1'b0;
            timeout_status <= 1'b0;
            cmd_err_status <= 1'b0;
            bit_count      <= 4'b0;
            divider_count  <= 32'b0;
            timeout_count  <= 32'b0;
            case (mmio_wdata[2:0])
              3'd1: state <= bus_active ? ST_RESTART_RELEASE_SDA : ST_START_WAIT;
              3'd2: begin
                if (bus_active) state <= ST_STOP_LOW;
                else begin busy <= 1'b0; done_status <= 1'b1; cmd_err_status <= 1'b1; end
              end
              3'd3: begin
                if (bus_active) begin tx_shift <= tx_reg[7:0]; state <= ST_WRITE_LOW; end
                else begin busy <= 1'b0; done_status <= 1'b1; cmd_err_status <= 1'b1; end
              end
              3'd4: begin
                if (bus_active) begin
                  rx_shift <= 8'b0;
                  ack_after_read <= mmio_wdata[8];
                  state <= ST_READ_LOW;
                end else begin busy <= 1'b0; done_status <= 1'b1; cmd_err_status <= 1'b1; end
              end
              3'd5: begin
                // Send {TARGET[6:0], W=0} as the standard address byte.
                if (bus_active) begin tx_shift <= {target_reg[6:0], 1'b0}; state <= ST_WRITE_LOW; end
                else begin busy <= 1'b0; done_status <= 1'b1; cmd_err_status <= 1'b1; end
              end
              3'd6: begin
                // Send {TARGET[6:0], R=1} as the standard address byte.
                if (bus_active) begin tx_shift <= {target_reg[6:0], 1'b1}; state <= ST_WRITE_LOW; end
                else begin busy <= 1'b0; done_status <= 1'b1; cmd_err_status <= 1'b1; end
              end
              default: begin busy <= 1'b0; done_status <= 1'b1; cmd_err_status <= 1'b1; end
            endcase
          end else begin
            busy <= 1'b0;
            done_status <= 1'b1;
            cmd_err_status <= 1'b1;
          end
        end
      end else begin
        if (wait_for_scl && ((!scl_filtered) || (wait_for_sda_high && !sda_filtered))) begin
          divider_count <= 32'b0;
          if (timeout_count >= (TIMEOUT_CYCLES - 1)) begin
            state <= ST_IDLE;
            busy <= 1'b0;
            done_status <= 1'b1;
            timeout_status <= 1'b1;
            bus_active <= 1'b0;
            timeout_count <= 32'b0;
          end else begin
            timeout_count <= timeout_count + 1'b1;
          end
        end else begin
          timeout_count <= 32'b0;
          if (divider_count >= clkdiv_reg[15:0]) begin
            divider_count <= 32'b0;
            case (state)
              ST_START_WAIT: state <= ST_START_SDA;
              ST_START_SDA: state <= ST_START_SCL;
              ST_START_SCL: begin
                state <= ST_ACTIVE_IDLE;
                busy <= 1'b0;
                done_status <= 1'b1;
                bus_active <= 1'b1;
              end

              ST_RESTART_RELEASE_SDA: state <= ST_RESTART_WAIT_HIGH;
              ST_RESTART_WAIT_HIGH: state <= ST_RESTART_SDA;
              ST_RESTART_SDA: state <= ST_START_SCL;

              ST_STOP_LOW: state <= ST_STOP_WAIT_HIGH;
              ST_STOP_WAIT_HIGH: state <= ST_STOP_RELEASE;
              ST_STOP_RELEASE: begin
                state <= ST_IDLE;
                busy <= 1'b0;
                done_status <= 1'b1;
                bus_active <= 1'b0;
              end

              ST_WRITE_LOW: state <= ST_WRITE_HIGH;
              ST_WRITE_HIGH: begin
                if (bit_count == 4'd7) begin
                  state <= ST_WRITE_ACK_LOW;
                end else begin
                  bit_count <= bit_count + 1'b1;
                  tx_shift <= {tx_shift[6:0], 1'b0};
                  state <= ST_WRITE_LOW;
                end
              end
              ST_WRITE_ACK_LOW: state <= ST_WRITE_ACK_HIGH;
              ST_WRITE_ACK_HIGH: begin
                if (sda_filtered) nack_status <= 1'b1;
                state <= ST_WRITE_END;
              end
              ST_WRITE_END: begin
                state <= ST_ACTIVE_IDLE;
                busy <= 1'b0;
                done_status <= 1'b1;
              end

              ST_READ_LOW: state <= ST_READ_HIGH;
              ST_READ_HIGH: begin
                rx_shift <= {rx_shift[6:0], sda_filtered};
                if (bit_count == 4'd7) begin
                  state <= ST_READ_ACK_LOW;
                end else begin
                  bit_count <= bit_count + 1'b1;
                  state <= ST_READ_LOW;
                end
              end
              ST_READ_ACK_LOW: state <= ST_READ_ACK_HIGH;
              ST_READ_ACK_HIGH: state <= ST_READ_END;
              ST_READ_END: begin
                rx_reg <= rx_shift;
                state <= ST_ACTIVE_IDLE;
                busy <= 1'b0;
                done_status <= 1'b1;
              end

              default: begin
                state <= ST_IDLE;
                busy <= 1'b0;
                done_status <= 1'b1;
              end
            endcase
          end else begin
            divider_count <= divider_count + 1'b1;
          end
        end
      end
    end
  end
endmodule
