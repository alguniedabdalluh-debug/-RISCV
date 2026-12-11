`timescale 1ns/1ps

module i2c_sensor_register_bfm (
  input  logic scl,
  input  logic sda,
  output logic sda_drive_low,
  output logic done
);
  logic [7:0] registers [0:255];
  logic [7:0] pointer;
  logic [7:0] rx_byte;
  logic [7:0] tx_byte;
  integer i;

  task automatic wait_start;
    logic found;
    begin
      found = 1'b0;
      while (!found) begin
        @(negedge sda);
        if (scl === 1'b1) found = 1'b1;
      end
    end
  endtask

  task automatic wait_stop;
    logic found;
    begin
      found = 1'b0;
      while (!found) begin
        @(posedge sda);
        if (scl === 1'b1) found = 1'b1;
      end
    end
  endtask

  task automatic receive_byte(output logic [7:0] value);
    integer bit_index;
    begin
      value = 8'b0;
      for (bit_index = 7; bit_index >= 0; bit_index = bit_index - 1) begin
        @(posedge scl);
        value[bit_index] = sda;
      end
      @(negedge scl);
    end
  endtask

  task automatic send_ack;
    begin
      // Called while SCL is LOW after the eighth data bit.
      sda_drive_low = 1'b1;
      @(posedge scl);
      if (sda !== 1'b0) $fatal(1, "Sensor ACK was not observed by the master");
      @(negedge scl);
      sda_drive_low = 1'b0;
    end
  endtask

  task automatic send_read_byte(input logic [7:0] value);
    integer bit_index;
    begin
      // The bus is in ACTIVE_IDLE with SCL LOW. Present MSB before first rise.
      sda_drive_low = ~value[7];
      for (bit_index = 7; bit_index >= 0; bit_index = bit_index - 1) begin
        @(posedge scl);
        if (bit_index > 0) begin
          @(negedge scl);
          sda_drive_low = ~value[bit_index-1];
        end
      end
      // Release SDA for the controller's ninth-clock ACK/NACK response.
      @(negedge scl);
      sda_drive_low = 1'b0;
      @(posedge scl);
      if (sda !== 1'b1)
        $fatal(1, "Master should NACK the last byte in this CPU demonstration");
      @(negedge scl);
    end
  endtask

  initial begin
    sda_drive_low = 1'b0;
    done = 1'b0;
    pointer = 8'b0;
    for (i = 0; i < 256; i = i + 1) registers[i] = 8'b0;
    registers[8'h02] = 8'h5A;
    registers[8'h03] = 8'hC3;

    // CPU firmware sequence: START, address-W, pointer-write, repeated START,
    // address-R, read one byte (NACK), STOP. This is a stateful register target.
    wait_start();
    receive_byte(rx_byte);
    if (rx_byte !== 8'hA0) $fatal(1, "Expected sensor address+W A0, got %02h", rx_byte);
    send_ack();

    receive_byte(rx_byte);
    pointer = rx_byte;
    if (pointer !== 8'h02) $fatal(1, "Expected register pointer 02, got %02h", pointer);
    send_ack();

    wait_start();
    receive_byte(rx_byte);
    if (rx_byte !== 8'hA1) $fatal(1, "Expected sensor address+R A1, got %02h", rx_byte);
    send_ack();

    tx_byte = registers[pointer];
    send_read_byte(tx_byte);
    wait_stop();
    done = 1'b1;
  end
endmodule
