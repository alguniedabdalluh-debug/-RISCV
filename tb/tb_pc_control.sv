\timescale 1ns/1ps
module pc_control_sensor_bfm(
  input logic clk,
  input logic scl,
  input logic sda,
  input logic nack_next_address,
  input logic stretch_next_address,
  output logic scl_drive_low,
  output logic sda_drive_low,
  output logic nack_seen,
  output logic stretch_seen
);
  logic [7:0] value;
  logic expect_write=0;
  task automatic wait_start;
    begin : start_wait
      forever begin @(negedge sda); if(scl===1'b1) disable start_wait; end
    end
  endtask
  task automatic wait_stop;
    begin : stop_wait
      forever begin @(posedge sda); if(scl===1'b1) disable stop_wait; end
    end
  endtask
  task automatic receive_byte(output logic [7:0] v);
    integer b;
    begin v=0;for(b=7;b>=0;b=b-1)begin @(posedge scl);v[b]=sda;end @(negedge scl);end
  endtask
  task automatic ack;
    begin sda_drive_low=1;@(posedge scl);if(sda!==0)$fatal(1,"sensor ACK missing");@(negedge scl);sda_drive_low=0;end
  endtask
  task automatic send_byte(input logic [7:0] v);
    integer b;
    begin
      sda_drive_low=~v[7];
      for(b=7;b>=0;b=b-1)begin @(posedge scl);if(b>0)begin @(negedge scl);sda_drive_low=~v[b-1];end end
      @(negedge scl);sda_drive_low=0;@(posedge scl);if(sda!==1)$fatal(1,"master did not NACK final byte");@(negedge scl);
    end
  endtask
  initial begin
    scl_drive_low=0;
    sda_drive_low=0;
    nack_seen=0;
    stretch_seen=0;
    forever begin
      wait_start();receive_byte(value);
      if(value!==8'hA0)$fatal(1,"sensor expected A0, got %02h",value);
      if(nack_next_address) begin
        // Deliberately withhold the address ACK; the CPU must return I2C_NACK.
        nack_seen=1;
        wait_stop();
      end else if(stretch_next_address) begin
        // Hold SCL beyond the controller timeout at the address ACK phase.
        // No STOP is expected because the controller aborts and drops bus_active.
        stretch_seen=1;
        scl_drive_low=1;
        repeat(101_000) @(posedge clk);
        scl_drive_low=0;
      end else begin
        ack();receive_byte(value);
        if(value!==(expect_write?8'h03:8'h02))
          $fatal(1,"sensor register mismatch expected %02h, got %02h",expect_write?8'h03:8'h02,value);
        ack();
        if(expect_write) begin
          receive_byte(value);
          if(value!==8'hC3)$fatal(1,"sensor expected write data C3, got %02h",value);
          ack();wait_stop();expect_write=0;
        end else begin
          wait_start();receive_byte(value);
          if(value!==8'hA1)$fatal(1,"sensor expected A1, got %02h",value);
          ack();send_byte(8'h5A);wait_stop();
        end
      end
    end
  end
endmodule

module tb_pc_control;
  localparam integer CLKS_PER_BIT=434;
  logic clk=0,reset_n=0,ext_irq=0,uart_rx=1;
  wire uart_tx;
  logic scl_drive_low,sda_drive_low;
  logic [7:0] led;
  logic [31:0] pc_debug,retired_count_debug;
  logic trap_debug,i2c_irq_debug,uart_irq_debug,core_irq_debug;
  tri1 scl;tri1 sda;
  logic [7:0] tx_bytes[0:23],rx_bytes[0:23];
  integer tx_length,trap_count=0;
  logic [7:0] uart_rx_sample;
  logic nack_next_address=0,stretch_next_address=0;
  logic sensor_scl_drive_low,sensor_nack_seen,sensor_stretch_seen;
  wire sensor_sda_drive_low;
  assign scl=(scl_drive_low||sensor_scl_drive_low)?1'b0:1'bz;
  assign sda=(sda_drive_low||sensor_sda_drive_low)?1'b0:1'bz;
  always #10 clk=~clk;
  always @(posedge clk)if(trap_debug)trap_count=trap_count+1;

  rv32_mmio_i2c_demo_top #(
    .RESET_PC(32'h80000000),.DMEM_BASE(32'h90000000),
    .IMEM_WORDS(512),.IMEM_INIT_WORDS(512),.DMEM_WORDS(64),
    .CLK_HZ(50_000_000),.I2C_HZ(100_000),.I2C_TIMEOUT_CYCLES(100_000),
    .UART_BAUD_RATE(115_200),
    .IMEM_INIT_FILE("firmware/pc_control_imem.hex"),
    .DMEM_INIT_FILE("firmware/pc_control_dmem.hex")
  ) dut(
    .clk(clk),.reset_n(reset_n),.ext_irq(ext_irq),.scl_in(scl),.sda_in(sda),
    .uart_rx(uart_rx),.uart_tx(uart_tx),.scl_drive_low(scl_drive_low),
    .sda_drive_low(sda_drive_low),.led(led),.pc_debug(pc_debug),
    .retired_count_debug(retired_count_debug),.trap_debug(trap_debug),
    .i2c_irq_debug(i2c_irq_debug),.uart_irq_debug(uart_irq_debug),.core_irq_debug(core_irq_debug)
  );
  pc_control_sensor_bfm sensor(
    .clk(clk),.scl(scl),.sda(sda),
    .nack_next_address(nack_next_address),.stretch_next_address(stretch_next_address),
    .scl_drive_low(sensor_scl_drive_low),.sda_drive_low(sensor_sda_drive_low),
    .nack_seen(sensor_nack_seen),.stretch_seen(sensor_stretch_seen)
  );

  function automatic [15:0] crc_tx(input integer count);
    integer n,b;reg [15:0] c;
    begin c=16'hFFFF;for(n=0;n<count;n=n+1)begin c=c^{tx_bytes[2+n],8'h00};for(b=0;b<8;b=b+1)c=c[15]?((c<<1)^16'h1021):(c<<1);end crc_tx=c;end
  endfunction
  function automatic [15:0] crc_rx(input integer count);
    integer n,b;reg [15:0] c;
    begin c=16'hFFFF;for(n=0;n<count;n=n+1)begin c=c^{rx_bytes[2+n],8'h00};for(b=0;b<8;b=b+1)c=c[15]?((c<<1)^16'h1021):(c<<1);end crc_rx=c;end
  endfunction
  task automatic send_uart_byte(input logic [7:0] v);
    integer b;
    begin uart_rx=0;repeat(CLKS_PER_BIT)@(posedge clk);for(b=0;b<8;b=b+1)begin uart_rx=v[b];repeat(CLKS_PER_BIT)@(posedge clk);end uart_rx=1;repeat(CLKS_PER_BIT)@(posedge clk);end
  endtask
  task automatic receive_uart_byte;
    integer b;
    begin wait(uart_tx===0);repeat(CLKS_PER_BIT+CLKS_PER_BIT/2)@(posedge clk);for(b=0;b<8;b=b+1)begin uart_rx_sample[b]=uart_tx;repeat(CLKS_PER_BIT)@(posedge clk);end if(uart_tx!==1)$fatal(1,"bad UART stop bit");repeat(CLKS_PER_BIT/2)@(posedge clk);end
  endtask
  task automatic send_frame(input logic [7:0] cmd,input logic [7:0] seq_id,
    input integer len,input logic [7:0] p0,input logic [7:0] p1,input logic [7:0] p2,input logic corrupt);
    reg [15:0] c;integer n;
    begin
      tx_bytes[0]=8'hA5;tx_bytes[1]=8'h5A;tx_bytes[2]=1;tx_bytes[3]=cmd;tx_bytes[4]=seq_id;tx_bytes[5]=len;
      if(len>0)tx_bytes[6]=p0;if(len>1)tx_bytes[7]=p1;if(len>2)tx_bytes[8]=p2;
      c=crc_tx(4+len);tx_bytes[6+len]=c[7:0]^(corrupt?8'h01:0);tx_bytes[7+len]=c[15:8];tx_length=8+len;
      for(n=0;n<tx_length;n=n+1)send_uart_byte(tx_bytes[n]);
    end
  endtask
  task automatic expect_response(input logic [7:0] cmd,input logic [7:0] seq_id,
    input integer plen,input logic [7:0] status,input logic [7:0] data0);
    reg [15:0] c;integer n;
    begin
      for(n=0;n<6;n=n+1)begin receive_uart_byte();rx_bytes[n]=uart_rx_sample;end
      if(rx_bytes[0]!==8'hA5||rx_bytes[1]!==8'h5A||rx_bytes[2]!==1||
         rx_bytes[3]!== (cmd|8'h80)||rx_bytes[4]!==seq_id||rx_bytes[5]!==plen)
        $fatal(1,"PC response header mismatch cmd=%02h seq=%02h len=%0d",cmd,seq_id,rx_bytes[5]);
      for(n=0;n<plen;n=n+1)begin receive_uart_byte();rx_bytes[6+n]=uart_rx_sample;end
      receive_uart_byte();rx_bytes[6+plen]=uart_rx_sample;receive_uart_byte();rx_bytes[7+plen]=uart_rx_sample;
      c=crc_rx(4+plen);
      if({rx_bytes[7+plen],rx_bytes[6+plen]}!==c)$fatal(1,"PC response CRC mismatch");
      if(rx_bytes[6]!==status)$fatal(1,"PC status expected %02h got %02h",status,rx_bytes[6]);
      if(plen>1&&rx_bytes[7]!==data0)$fatal(1,"PC data expected %02h got %02h",data0,rx_bytes[7]);
    end
  endtask

  initial begin
    $dumpfile("build/pc_control.vcd");$dumpvars(1,tb_pc_control);
    repeat(8)@(posedge clk);reset_n=1;
    wait(dut.u_uart.ctrl_reg===2'b11);repeat(8)@(posedge clk);
    send_frame(8'h01,8'h10,0,0,0,0,0);expect_response(8'h01,8'h10,1,0,0);
    send_frame(8'h02,8'h11,0,0,0,0,0);expect_response(8'h02,8'h11,6,0,1);
    if(rx_bytes[8]!==54||rx_bytes[9]!==7||rx_bytes[10]!==16||rx_bytes[11]!==1)$fatal(1,"GET_INFO payload mismatch");
    send_frame(8'h01,8'h12,0,0,0,0,1);expect_response(8'h01,8'h12,1,7,0);
    send_frame(8'h10,8'h13,1,8'h50,0,0,0);expect_response(8'h10,8'h13,1,1,0);
    send_frame(8'h55,8'h14,0,0,0,0,0);expect_response(8'h55,8'h14,1,6,0);
    send_frame(8'h10,8'h15,2,8'h50,8'h02,0,0);expect_response(8'h10,8'h15,2,0,8'h5A);
    sensor.expect_write=1;
    send_frame(8'h11,8'h16,3,8'h50,8'h03,8'hC3,0);
    expect_response(8'h11,8'h16,1,0,0);
    if(sensor.expect_write!==0)$fatal(1,"PC WRITE_REG BFM did not observe STOP");

    // NACK the next sensor address and verify the framed I2C_NACK response.
    nack_next_address=1;
    send_frame(8'h10,8'h18,2,8'h50,8'h02,0,0);
    wait(sensor_nack_seen);
    nack_next_address=0;
    expect_response(8'h10,8'h18,1,3,0);
    if(scl!==1||sda!==1)$fatal(1,"I2C bus not released after address NACK");

    // Prove that the controller and sensor BFM recover after NACK.
    send_frame(8'h10,8'h19,2,8'h50,8'h02,0,0);
    expect_response(8'h10,8'h19,2,0,8'h5A);

    // Stretch SCL through the controller's 100,000-cycle timeout.
    stretch_next_address=1;
    send_frame(8'h10,8'h1A,2,8'h50,8'h02,0,0);
    wait(sensor_stretch_seen);
    stretch_next_address=0;
    expect_response(8'h10,8'h1A,1,4,0);
    if(scl!==1||sda!==1)$fatal(1,"I2C bus not released after controller timeout");

    // The next valid I2C command must still succeed after timeout recovery.
    send_frame(8'h10,8'h1B,2,8'h50,8'h02,0,0);
    expect_response(8'h10,8'h1B,2,0,8'h5A);

    // Leave a valid-looking request header incomplete, then verify timeout resynchronization.
    send_uart_byte(8'hA5);
    send_uart_byte(8'h5A);
    send_uart_byte(8'h01);
    send_uart_byte(8'h01);
    send_uart_byte(8'h55);
    send_uart_byte(8'h03);
    repeat(250_100)@(posedge clk);
    send_frame(8'h01,8'h1C,0,0,0,0,0);
    expect_response(8'h01,8'h1C,1,0,0);
    repeat(10)@(posedge clk);
    if(sensor.expect_write!==0)$fatal(1,"PC WRITE_REG BFM did not observe STOP");
    if(trap_count!=0)$fatal(1,"unexpected trap count %0d",trap_count);
    if(uart_irq_debug!==0||core_irq_debug!==0)$fatal(1,"polling profile unexpectedly asserted IRQ");
    if(scl!==1||sda!==1)$fatal(1,"I2C bus not released after PC request");
    $display("PASS PC CONTROL: PING/INFO, CRC/length/command rejection, READ_REG/WRITE_REG, I2C_NACK status=3 with recovery, I2C_TIMEOUT status=4 with recovery, truncated-frame resynchronization, CRC-checked responses");
    $finish;
  end
  initial begin #200_000_000;$fatal(1,"PC-control E2E timeout pc=%08h retired=%0d",pc_debug,retired_count_debug);end
endmodule