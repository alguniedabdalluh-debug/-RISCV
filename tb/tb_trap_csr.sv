`timescale 1ns/1ps
module tb_trap_csr;
  logic imem_access_fault = 1'b0;
  logic dmem_access_fault = 1'b0;
  logic clk=0, reset_n=0, ext_irq=0;
  logic [31:0] imem_addr, imem_rdata, dmem_addr, dmem_wdata, dmem_rdata;
  logic [3:0] dmem_wstrb;
  logic trap_taken;
  logic [31:0] pc_debug, retire_count_debug;
  logic [31:0] imem [0:127];
  logic [31:0] dmem [0:127];
  integer i,j;

  rv32im_zicsr_singlecycle_core dut(.*);
  rv32_retirement_trace_monitor #(.TRACE_PATH("build/trap_retirement_trace.csv")) u_retirement_trace(
    .clk(clk), .reset_n(reset_n),
    .pc(dut.pc), .instruction(dut.insn), .next_pc(dut.npc),
    .rd(dut.rd), .reg_write_intent(dut.regwe), .rd_value(dut.rdval),
    .trap(dut.exc), .trap_cause(dut.trap_cause), .trap_value(dut.trap_value),
    .effective_address(dut.ea), .memory_address(dmem_addr),
    .memory_read_data(dmem_rdata), .memory_write_data(dmem_wdata),
    .memory_write_strobes(dmem_wstrb), .csr_write(dut.csrwe),
    .csr_address(dut.ca), .csr_old_value(dut.csr_old), .csr_new_value(dut.csr_new),
    .mstatus(dut.mstatus), .mepc(dut.mepc), .mcause(dut.mcause), .mtval(dut.mtval),
    .retired_count(retire_count_debug), .x0_is_zero(dut.x[0] == 32'b0)
  );
  always #5 clk=~clk;
  always @* begin
    imem_rdata=imem[imem_addr[8:2]];
    dmem_rdata=dmem[dmem_addr[8:2]];
  end
  always @(posedge clk) begin
    if(reset_n)
      for(j=0;j<4;j=j+1)
        if(dmem_wstrb[j])
          dmem[dmem_addr[8:2]][8*j+:8] <= dmem_wdata[8*j+:8];
  end

  function automatic [31:0] enc_i(input [11:0] imm,input [4:0] rs1,
                                  input [2:0] f3,input [4:0] rd,
                                  input [6:0] opcode);
    enc_i={imm,rs1,f3,rd,opcode};
  endfunction
  function automatic [31:0] enc_s(input [11:0] imm,input [4:0] rs2,
                                  input [4:0] rs1,input [2:0] f3);
    enc_s={imm[11:5],rs2,rs1,f3,imm[4:0],7'b0100011};
  endfunction
  function automatic [31:0] enc_b(input [12:0] imm,input [4:0] rs2,
                                  input [4:0] rs1,input [2:0] f3);
    enc_b={imm[12],imm[10:5],rs2,rs1,f3,imm[4:1],imm[11],7'b1100011};
  endfunction
  function automatic [31:0] enc_j(input [20:0] imm,input [4:0] rd);
    enc_j={imm[20],imm[10:1],imm[11],imm[19:12],rd,7'b1101111};
  endfunction

  task automatic ck(input bit ok,input [255:0] msg);
    if(!ok) begin $display("FAIL %0s pc=%h",msg,pc_debug); $fatal(1); end
  endtask

  task automatic run_trap_case(input [31:0] trap_inst,
                               input [31:0] expected_cause,
                               input [31:0] expected_tval,
                               input [255:0] label);
    integer k;
    begin
      for(k=0;k<128;k=k+1) begin imem[k]=32'h00000013; dmem[k]=0; end
      imem[0]=enc_i(12'h100,5'd0,3'b000,5'd1,7'b0010011);
      imem[1]=enc_i(12'h305,5'd1,3'b001,5'd0,7'b1110011);
      imem[2]=enc_i(12'd8,5'd0,3'b000,5'd4,7'b0010011);
      imem[3]=enc_i(12'h300,5'd4,3'b001,5'd0,7'b1110011);
      imem[4]=trap_inst;
      imem[5]=enc_i(12'd77,5'd0,3'b000,5'd3,7'b0010011);
      imem[64]=enc_i(12'd20,5'd0,3'b000,5'd2,7'b0010011);
      imem[65]=enc_i(12'h341,5'd2,3'b001,5'd0,7'b1110011);
      imem[66]=32'h30200073;
      ext_irq=0; reset_n=0; #12 reset_n=1;
      repeat(12) @(posedge clk);
      #1;
      ck(dut.mcause===expected_cause,{label," cause"});
      ck(dut.mtval===expected_tval,{label," tval"});
      ck(dut.mepc===32'd20,{label," MRET return PC"});
      ck(dut.x[3]===32'd77,{label," resumed instruction"});
      ck(dut.mstatus[3]===1'b1,{label," MIE restored"});
      ck(dut.mstatus[7]===1'b1,{label," MPIE set"});
      ck(dut.mstatus[12:11]===2'b11,{label," MPP remains Machine"});
      ck(dmem[0]===32'd0,{label," no unintended store"});
    end
  endtask


  // Run a synchronous machine-mode exception while MEI is already pending
  // and both MIE/MEIE are enabled. This checks exception class priority,
  // precise trap metadata, retirement suppression and preservation of MEI.
  task automatic run_mei_priority_case(
    input logic [31:0] trap_inst,
    input logic [31:0] expected_cause,
    input logic [31:0] expected_tval,
    input logic [255:0] label
  );
    integer k;
    logic [31:0] retired_before;
    begin
      for(k=0;k<128;k=k+1) begin
        imem[k]=32'h00000013;
        dmem[k]=32'b0;
      end
      imem[0]=enc_i(12'h100,5'd0,3'b000,5'd1,7'b0010011); // mtvec=0x100
      imem[1]=enc_i(12'h305,5'd1,3'b001,5'd0,7'b1110011);
      imem[2]=enc_i(12'd8,5'd0,3'b000,5'd1,7'b0010011); // MIE=1
      imem[3]=enc_i(12'h300,5'd1,3'b001,5'd0,7'b1110011);
      imem[4]=enc_i(12'h800,5'd0,3'b000,5'd2,7'b0010011); // MEIE=1
      imem[5]=enc_i(12'h304,5'd2,3'b001,5'd0,7'b1110011);
      imem[6]=trap_inst; // synchronous exception at PC=0x18
      ext_irq=1;
      imem_access_fault=0;
      dmem_access_fault=0;
      reset_n=0;
      #12 reset_n=1;

      k=0;
      while((pc_debug!==32'd24) && (k<40)) begin
        @(negedge clk);
        k=k+1;
      end
      #1;
      ck(pc_debug===32'd24,{label," reached faulting PC"});
      ck(dut.ext_irq_sync===1'b1,{label," MEI synchronized"});
      ck(dut.mstatus[3]===1'b1 && dut.mie[11]===1'b1,
         {label," MIE and MEIE enabled"});
      ck(dut.exc===1'b1 && trap_taken===1'b1,
         {label," synchronous trap asserted"});
      ck(dut.trap_cause===expected_cause,{label," synchronous cause wins"});
      ck(dut.trap_value===expected_tval,{label," synchronous mtval"});
      ck(dmem_wstrb===4'b0000 && dut.csrwe===1'b0,
         {label," no memory or CSR side effect"});
      retired_before=retire_count_debug;

      @(posedge clk); #1;
      ck(dut.mcause===expected_cause,{label," mcause committed"});
      ck(dut.mepc===32'd24,{label," mepc records faulting PC"});
      ck(dut.mtval===expected_tval,{label," mtval committed"});
      ck(pc_debug===32'h00000100,{label," direct mtvec selected"});
      ck(dut.mstatus[3]===1'b0 && dut.mstatus[7]===1'b1,
         {label," MIE/MPIE trap stacking"});
      ck(dut.ext_irq_sync===1'b1 && dut.mie[11]===1'b1,
         {label," MEI remains pending"});
      ck(retire_count_debug===retired_before,
         {label," faulting instruction not retired"});
      if(trap_inst[11:7]!==5'd0)
        ck(dut.x[trap_inst[11:7]]===32'b0,{label," no destination register write"});
      ck(dmem[0]===32'b0,{label," no data-memory modification"});
      repeat(3) @(posedge clk); #1;
      ck(trap_taken===1'b0 && dut.mcause===expected_cause,
         {label," pending MEI does not immediately retrap"});
    end
  endtask

  initial begin
    $dumpfile("build/trap_csr.vcd");
    $dumpvars(0, tb_trap_csr);
    for(i=0;i<128;i=i+1) begin imem[i]=32'h00000013; dmem[i]=0; end

    run_trap_case(32'h00000073,32'd11,32'd0,"ECALL");
    run_trap_case(32'h00100073,32'd3,32'd16,"EBREAK");
    run_trap_case(32'hffffffff,32'd2,32'hffffffff,"illegal instruction");
    run_trap_case(enc_i(12'h400,5'd0,3'b001,5'd5,7'b0010011),32'd2,
                  enc_i(12'h400,5'd0,3'b001,5'd5,7'b0010011),"illegal SLLI upper immediate");
    run_trap_case({7'b0100000,5'd1,5'd0,3'b001,5'd5,7'b0110011},32'd2,
                  {7'b0100000,5'd1,5'd0,3'b001,5'd5,7'b0110011},"illegal SLL funct7");
    run_trap_case(enc_i(12'd0,5'd0,3'b011,5'd5,7'b0000011),32'd2,
                  enc_i(12'd0,5'd0,3'b011,5'd5,7'b0000011),"illegal load funct3");
    run_trap_case(enc_s(12'd0,5'd0,5'd0,3'b011),32'd2,
                  enc_s(12'd0,5'd0,5'd0,3'b011),"illegal store funct3");
    run_trap_case(32'h0000100f,32'd2,32'h0000100f,"FENCE.I unsupported without Zifencei");
    run_trap_case(enc_i(12'd1,5'd0,3'b010,5'd5,7'b0000011),32'd4,32'd1,"misaligned LW");
    run_trap_case(enc_i(12'd1,5'd0,3'b001,5'd5,7'b0000011),32'd4,32'd1,"misaligned LH");
    run_trap_case(enc_s(12'd1,5'd0,5'd0,3'b010),32'd6,32'd1,"misaligned SW");
    run_trap_case(enc_s(12'd1,5'd0,5'd0,3'b001),32'd6,32'd1,"misaligned SH");
    run_trap_case(enc_j(21'd2,5'd0),32'd0,32'd18,"misaligned JAL target");
    run_trap_case(enc_i(12'd2,5'd0,3'b000,5'd0,7'b1100111),32'd0,32'd2,"misaligned JALR target");
    run_trap_case(enc_b(13'd2,5'd0,5'd0,3'b000),32'd0,32'd18,"misaligned branch target");
    run_trap_case(enc_i(12'hC00,5'd1,3'b001,5'd0,7'b1110011),32'd2,
                  enc_i(12'hC00,5'd1,3'b001,5'd0,7'b1110011),"write read-only cycle CSR");
    run_trap_case(enc_i(12'hC00,5'd1,3'b010,5'd5,7'b1110011),32'd2,
                  enc_i(12'hC00,5'd1,3'b010,5'd5,7'b1110011),"CSRRS write to read-only cycle CSR");
    run_trap_case(enc_i(12'hC00,5'd1,3'b011,5'd5,7'b1110011),32'd2,
                  enc_i(12'hC00,5'd1,3'b011,5'd5,7'b1110011),"CSRRC write to read-only cycle CSR");
    run_trap_case(enc_i(12'hC00,5'd1,3'b110,5'd5,7'b1110011),32'd2,
                  enc_i(12'hC00,5'd1,3'b110,5'd5,7'b1110011),"CSRRSI write to read-only cycle CSR");
    run_trap_case(enc_i(12'hC00,5'd1,3'b111,5'd5,7'b1110011),32'd2,
                  enc_i(12'hC00,5'd1,3'b111,5'd5,7'b1110011),"CSRRCI write to read-only cycle CSR");
    run_trap_case(enc_i(12'h7FF,5'd0,3'b010,5'd5,7'b1110011),32'd2,
                  enc_i(12'h7FF,5'd0,3'b010,5'd5,7'b1110011),"access unsupported CSR");

    // Machine external interrupt in vectored mtvec mode: BASE + 4*cause.
    for(i=0;i<128;i=i+1) begin imem[i]=32'h00000013; dmem[i]=0; end
    imem[0]=enc_i(12'h101,5'd0,3'b000,5'd1,7'b0010011);
    imem[1]=enc_i(12'h305,5'd1,3'b001,5'd0,7'b1110011);
    imem[2]=enc_i(12'd8,5'd0,3'b000,5'd4,7'b0010011);
    imem[3]=enc_i(12'h300,5'd4,3'b001,5'd0,7'b1110011);
    imem[4]=enc_i(12'h800,5'd0,3'b000,5'd5,7'b0010011); // -2048 sets MEIE after mask
    imem[5]=enc_i(12'h304,5'd5,3'b001,5'd0,7'b1110011);
    reset_n=0; ext_irq=0; #12 reset_n=1;
    repeat(6) @(posedge clk);
    #1 ext_irq=1;
    repeat(2) @(posedge clk); #1;
    ck(trap_taken===1'b1,"synchronized interrupt request recognized");
    @(posedge clk); #1 ext_irq=0;
    ck(pc_debug===32'h0000012c,"vectored interrupt PC");
    ck(dut.mcause===32'h8000000b,"interrupt mcause");
    ck(dut.mepc===32'd32,"interrupt mepc after two-stage synchronization");
    ck(dut.mtval===32'd0,"interrupt mtval");
    ck(dut.mstatus[3]===1'b0 && dut.mstatus[7]===1'b1,"interrupt MIE stacking");
    ck(dut.mtvec===32'h00000101,"vectored mtvec retained");

    // A synchronous instruction-fetch access fault must win over a
    // simultaneously pending machine-external interrupt.
    reset_n=0; ext_irq=0; imem_access_fault=0; #12 reset_n=1;
    @(negedge clk);
    dut.mstatus=32'h00000008;
    dut.mie=32'h00000800;
    // Assert both conditions before the synchronized IRQ can be sampled.
    imem_access_fault=1;
    ext_irq=1;
    wait(dut.ext_irq_sync===1'b1);
    #1;
    ck(dut.exc===1'b1,"fetch fault asserted with pending external interrupt");
    ck(dut.trap_cause===32'd1,"instruction access fault priority over interrupt");
    ck(dut.trap_value===pc_debug,"instruction access fault mtval is faulting PC");
    @(posedge clk); #1;
    ck(dut.mcause===32'd1,"fetch fault cause committed ahead of interrupt");
    ck(dut.mepc===32'd0,"fetch fault mepc records current PC");
    ck(dut.mtval===32'd0,"fetch fault mtval records current PC");

    // A pending MEI must not hide a synchronous exception from the current
    // load. Keep the interrupt pending while enabling MIE/MEIE, then execute
    // either a misaligned load or an aligned load with access_fault asserted.
    for(i=0;i<128;i=i+1) begin imem[i]=32'h00000013; dmem[i]=0; end
    imem[0]=enc_i(12'h100,5'd0,3'b000,5'd1,7'b0010011); // mtvec=0x100
    imem[1]=enc_i(12'h305,5'd1,3'b001,5'd0,7'b1110011);
    imem[2]=enc_i(12'd8,5'd0,3'b000,5'd1,7'b0010011); // MIE=1
    imem[3]=enc_i(12'h300,5'd1,3'b001,5'd0,7'b1110011);
    imem[4]=enc_i(12'h800,5'd0,3'b000,5'd2,7'b0010011); // MEIE mask
    imem[5]=enc_i(12'h304,5'd2,3'b001,5'd0,7'b1110011);
    imem[6]=enc_i(12'd1,5'd0,3'b010,5'd5,7'b0000011); // misaligned LW
    ext_irq=1; imem_access_fault=0; dmem_access_fault=0;
    reset_n=0; #12 reset_n=1;
    repeat(14) @(posedge clk); #1;
    ck(dut.mcause===32'd4,"misaligned load outranks pending MEI");
    ck(dut.mepc===32'd24,"misaligned load records faulting PC despite MEI");
    ck(dut.mtval===32'd1,"misaligned load records effective address");
    ck(dut.mtvec===32'h00000100,"misaligned-load trap uses direct handler");

    // Repeat with an aligned load and a data access fault.
    for(i=0;i<128;i=i+1) begin imem[i]=32'h00000013; dmem[i]=0; end
    imem[0]=enc_i(12'h100,5'd0,3'b000,5'd1,7'b0010011);
    imem[1]=enc_i(12'h305,5'd1,3'b001,5'd0,7'b1110011);
    imem[2]=enc_i(12'd8,5'd0,3'b000,5'd1,7'b0010011);
    imem[3]=enc_i(12'h300,5'd1,3'b001,5'd0,7'b1110011);
    imem[4]=enc_i(12'h800,5'd0,3'b000,5'd2,7'b0010011);
    imem[5]=enc_i(12'h304,5'd2,3'b001,5'd0,7'b1110011);
    imem[6]=enc_i(12'd0,5'd0,3'b010,5'd5,7'b0000011); // aligned LW
    ext_irq=1; imem_access_fault=0; dmem_access_fault=1;
    reset_n=0; #12 reset_n=1;
    repeat(14) @(posedge clk); #1;
    ck(dut.mcause===32'd5,"load access fault outranks pending MEI");
    ck(dut.mepc===32'd24,"load access fault records faulting PC despite MEI");
    ck(dut.mtval===32'd0,"load access fault records effective address");

    // Store access faults also outrank MEI and must suppress the RAM write.
    for(i=0;i<128;i=i+1) begin imem[i]=32'h00000013; dmem[i]=0; end
    imem[0]=enc_i(12'h100,5'd0,3'b000,5'd1,7'b0010011);
    imem[1]=enc_i(12'h305,5'd1,3'b001,5'd0,7'b1110011);
    imem[2]=enc_i(12'd8,5'd0,3'b000,5'd1,7'b0010011);
    imem[3]=enc_i(12'h300,5'd1,3'b001,5'd0,7'b1110011);
    imem[4]=enc_i(12'h800,5'd0,3'b000,5'd2,7'b0010011);
    imem[5]=enc_i(12'h304,5'd2,3'b001,5'd0,7'b1110011);
    imem[6]=enc_s(12'd0,5'd0,5'd0,3'b010); // aligned SW
    ext_irq=1; imem_access_fault=0; dmem_access_fault=1;
    reset_n=0; #12 reset_n=1;
    repeat(14) @(posedge clk); #1;
    ck(dut.mcause===32'd7,"store access fault outranks pending MEI");
    ck(dut.mepc===32'd24,"store access fault records faulting PC despite MEI");
    ck(dut.mtval===32'd0,"store access fault records effective address");
    ck(dmem[0]===32'd0,"faulting store has no RAM side effect");

    // Misaligned stores must likewise win over an enabled external interrupt.
    for(i=0;i<128;i=i+1) begin imem[i]=32'h00000013; dmem[i]=0; end
    imem[0]=enc_i(12'h100,5'd0,3'b000,5'd1,7'b0010011);
    imem[1]=enc_i(12'h305,5'd1,3'b001,5'd0,7'b1110011);
    imem[2]=enc_i(12'd8,5'd0,3'b000,5'd1,7'b0010011);
    imem[3]=enc_i(12'h300,5'd1,3'b001,5'd0,7'b1110011);
    imem[4]=enc_i(12'h800,5'd0,3'b000,5'd2,7'b0010011);
    imem[5]=enc_i(12'h304,5'd2,3'b001,5'd0,7'b1110011);
    imem[6]=enc_s(12'd1,5'd0,5'd0,3'b010); // misaligned SW
    ext_irq=1; imem_access_fault=0; dmem_access_fault=0;
    reset_n=0; #12 reset_n=1;
    repeat(14) @(posedge clk); #1;
    ck(dut.mcause===32'd6,"misaligned store outranks pending MEI");
    ck(dut.mepc===32'd24,"misaligned store records faulting PC despite MEI");
    ck(dut.mtval===32'd1,"misaligned store records effective address");
    ck(dmem[0]===32'd0,"misaligned store has no RAM side effect");

    // Cross-class priority across multiple synchronous exception classes.
    run_mei_priority_case(32'h00000073,32'd11,32'd0,"ECALL");
    run_mei_priority_case(32'h00100073,32'd3,32'd24,"EBREAK");
    run_mei_priority_case(32'hffffffff,32'd2,32'hffffffff,"illegal instruction");
    run_mei_priority_case(
      enc_i(12'h7ff,5'd0,3'b010,5'd5,7'b1110011),
      32'd2,
      enc_i(12'h7ff,5'd0,3'b010,5'd5,7'b1110011),
      "illegal unsupported CSR read"
    );

    $display("PASS: synchronous traps, CSR and MRET, vectored interrupt, fetch/load/store faults, and ECALL/EBREAK/illegal-instruction/illegal-CSR priority over MEI");
    $finish;
  end
endmodule
