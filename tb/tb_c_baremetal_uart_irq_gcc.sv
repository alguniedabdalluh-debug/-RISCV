timescale 1ns/1ps
module tb_c_baremetal_uart_irq_gcc;
  localparam integer CLK_PERIOD_NS=20, BAUD_CYCLES=16;
  localparam logic [31:0] PASS_MAGIC=32'hC0DEC0DE;
  logic clk=0, reset_n=0, ext_irq=0, uart_rx=1, scl_in=1, sda_in=1;
  wire uart_tx, scl_drive_low, sda_drive_low;
  wire [7:0] led; wire [31:0] pc_debug, retired_count_debug;
  wire trap_debug, i2c_irq_debug, uart_irq_debug, core_irq_debug;
  integer trap_count=0, frame_index, wait_cycles;
  reg [7:0] sampled_byte; reg [7:0] banner[0:14];
  always #(CLK_PERIOD_NS/2) clk=~clk;
  always @(posedge clk) if(trap_debug) trap_count=trap_count+1;
  rv32_mmio_i2c_demo_top #(
    .RESET_PC(32'h80000000),.DMEM_BASE(32'h90000000),
    .IMEM_WORDS(1024),.IMEM_INIT_WORDS(1024),.DMEM_WORDS(64),
    .CLK_HZ(50_000_000),.I2C_HZ(100_000),.UART_BAUD_RATE(3_125_000),
    .IMEM_INIT_FILE(\"build/c_baremetal_uart_irq/imem.hex\"),
    .DMEM_INIT_FILE(\"build/c_baremetal_uart_irq/dmem.hex\")
  ) dut (
    .clk(clk),.reset_n(reset_n),.ext_irq(ext_irq),.scl_in(scl_in),.sda_in(sda_in),
    .uart_rx(uart_rx),.uart_tx(uart_tx),.scl_drive_low(scl_drive_low),.sda_drive_low(sda_drive_low),
    .led(led),.pc_debug(pc_debug),.retired_count_debug(retired_count_debug),
    .trap_debug(trap_debug),.i2c_irq_debug(i2c_irq_debug),.uart_irq_debug(uart_irq_debug),
    .core_irq_debug(core_irq_debug)
  );
  task automatic wait_for_stage(input logic [31:0] wanted,input integer limit);
    integer n; begin n=0; while((dut.dmem[17]!==wanted)&&(n<limit)) begin @(posedge clk);n=n+1;end
      if(dut.dmem[17]!==wanted) $fatal(1,\"Stage timeout wanted=%0d got=%0d pc=%08x\",wanted,dut.dmem[17],pc_debug);
    end
  endtask
  task automatic send_uart_byte(input logic [7:0] value);
    integer b; begin @(negedge clk);uart_rx=0;repeat(BAUD_CYCLES)@(negedge clk);
      for(b=0;b<8;b=b+1)begin uart_rx=value[b];repeat(BAUD_CYCLES)@(negedge clk);end
      uart_rx=1;repeat(BAUD_CYCLES)@(negedge clk);repeat(BAUD_CYCLES)@(negedge clk);
    end
  endtask
  task automatic send_bad_stop_frame(input logic [7:0] value);
    integer b;begin @(negedge clk);uart_rx=0;repeat(BAUD_CYCLES)@(negedge clk);
      for(b=0;b<8;b=b+1)begin uart_rx=value[b];repeat(BAUD_CYCLES)@(negedge clk);end
      uart_rx=0;repeat(BAUD_CYCLES)@(negedge clk);uart_rx=1;repeat(BAUD_CYCLES*3)@(negedge clk);
    end
  endtask
  task automatic receive_uart_byte(input logic [7:0] expected);
    integer b;begin @(negedge uart_tx);#(BAUD_CYCLES*CLK_PERIOD_NS*3/2);sampled_byte=0;
      for(b=0;b<8;b=b+1)begin sampled_byte[b]=uart_tx;#(BAUD_CYCLES*CLK_PERIOD_NS);end
      if(uart_tx!==1) $fatal(1,\"UART stop invalid, expected=%02x\",expected);
      if(sampled_byte!==expected)$fatal(1,\"UART TX mismatch got=%02x expected=%02x\",sampled_byte,expected);
    end
  endtask
  initial begin
    $dumpfile(\"build/c_baremetal_uart_irq_gcc.vcd\");$dumpvars(0,tb_c_baremetal_uart_irq_gcc);
    banner[0]=\"U\";banner[1]=\"A\";banner[2]=\"R\";banner[3]=\"T\";banner[4]=\" \";
    banner[5]=\"I\";banner[6]=\"R\";banner[7]=\"Q\";banner[8]=\" \";banner[9]=\"P\";
    banner[10]=\"A\";banner[11]=\"S\";banner[12]=\"S\";banner[13]=8'h0D;banner[14]=8'h0A;
    repeat(5)@(posedge clk);reset_n=1;
    fork
      begin:host_rx_stimulus
        wait_for_stage(1,10000);send_uart_byte(8'hC9);
        wait_for_stage(5,50000);send_bad_stop_frame(8'h53);
        wait_for_stage(7,50000);send_uart_byte(8'h31);send_uart_byte(8'h32);
      end
      begin:tx_pin_monitor
        receive_uart_byte(8'hA5);receive_uart_byte(8'h6D);
        for(frame_index=0;frame_index<15;frame_index=frame_index+1)receive_uart_byte(banner[frame_index]);
      end
    join
    wait_for_stage(15,100000);wait_cycles=0;
    while((dut.dmem[16]!==PASS_MAGIC)&&(wait_cycles<1000))begin @(posedge clk);wait_cycles=wait_cycles+1;end
    if(dut.dmem[16]!==PASS_MAGIC)$fatal(1,\"UART ISR PASS marker absent; pc=%08x retired=%0d traps=%0d\",pc_debug,retired_count_debug,trap_count);
    if(dut.dmem[18]!==2)$fatal(1,\"RX ISR count=%0d\",dut.dmem[18]);
    if(dut.dmem[19]!==2)$fatal(1,\"TX_DONE count=%0d\",dut.dmem[19]);
    if(dut.dmem[20]!==1)$fatal(1,\"FRAME_ERROR count=%0d\",dut.dmem[20]);
    if(dut.dmem[21]!==1)$fatal(1,\"RX_OVERRUN count=%0d\",dut.dmem[21]);
    if(dut.dmem[22]!==1)$fatal(1,\"CONFIG_ERROR count=%0d\",dut.dmem[22]);
    if(dut.dmem[23]!==1)$fatal(1,\"TX_OVERRUN count=%0d\",dut.dmem[23]);
    if(dut.dmem[24]!==7)$fatal(1,\"ISR count=%0d\",dut.dmem[24]);
    if(dut.dmem[25]!==2)$fatal(1,\"Last IRQ snapshot=%08x\",dut.dmem[25]);
    if(dut.dmem[26]!==32'h31)$fatal(1,\"Retained RX byte=%08x\",dut.dmem[26]);
    if(dut.dmem[27]!==1)$fatal(1,\"Combined RX/overrun not serviced\");
    if(dut.dmem[28]!==2)$fatal(1,\"Final UART STATUS=%08x\",dut.dmem[28]);
    if(dut.dmem[29]!==0)$fatal(1,\"Final IRQ_STATUS=%08x\",dut.dmem[29]);
    if(dut.dmem[30]!==0)$fatal(1,\"Spurious ISR count=%0d\",dut.dmem[30]);
    if(dut.dmem[31]!==32'hB17E4A68)$fatal(1,\"MUL result=%08x\",dut.dmem[31]);
    if(dut.dmem[32]!==32'h001003D0)$fatal(1,\"DIVU result=%08x\",dut.dmem[32]);
    if(dut.dmem[33]!==32'h00000108)$fatal(1,\"REMU result=%08x\",dut.dmem[33]);
    if(trap_count!=7)$fatal(1,\"Expected 7 Machine traps, got %0d\",trap_count);
    if(dut.u_core.mcause!==32'h8000000B)$fatal(1,\"mcause=%08x\",dut.u_core.mcause);
    if(dut.u_core.mstatus[3]!==1)$fatal(1,\"MRET did not restore MIE\");
    if(dut.u_core.ext_irq_sync!==0||uart_irq_debug!==0||core_irq_debug!==0)$fatal(1,\"UART IRQ did not deassert\");
    if(trap_debug!==0)$fatal(1,\"Trap remains active\");
    $display(\"PASS C BARE-METAL UART ISR GCC: RX/TX_DONE/FRAME/OVERRUN/CONFIG/TX_OVERRUN Machine ISR, RX read-clear, W1C, 7 traps, 17 UART TX bytes; retired=%0d\",retired_count_debug);
    $finish;
  end
  initial begin
    #20_000_000;$fatal(1,\"UART ISR regression timeout stage=%0d pc=%08x retired=%0d traps=%0d\",dut.dmem[17],pc_debug,retired_count_debug,trap_count);
  end
endmodule
