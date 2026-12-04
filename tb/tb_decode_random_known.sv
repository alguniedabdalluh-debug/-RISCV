`timescale 1ns/1ps
module tb_decode_random_known;
  logic imem_access_fault = 1'b0;
  logic dmem_access_fault = 1'b0;
  logic clk = 1'b0;
  logic reset_n = 1'b0;
  logic ext_irq = 1'b0;
  logic [31:0] imem_addr, imem_rdata;
  logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
  logic [3:0] dmem_wstrb;
  logic trap_taken;
  logic [31:0] pc_debug, retire_count_debug;
  logic [31:0] instruction;
  logic [31:0] rng_state;
  logic fault_before_edge;
  integer iteration;
  integer reg_index;

  rv32im_zicsr_singlecycle_core dut(.*);
  always #5 clk = ~clk;
  assign imem_rdata = instruction;
  assign dmem_rdata = 32'hA5C39E71;

  function automatic [31:0] xorshift32(input [31:0] value);
    reg [31:0] x;
    begin
      x = value;
      x = x ^ (x << 13);
      x = x ^ (x >> 17);
      x = x ^ (x << 5);
      xorshift32 = x;
    end
  endfunction

  task automatic check_known;
    reg [1023:0] observed;
    begin
      observed = {
        imem_addr, imem_rdata, dmem_addr, dmem_wdata, dmem_rdata,
        dmem_wstrb, trap_taken, pc_debug, retire_count_debug,
        dut.insn, dut.a, dut.b, dut.imm, dut.rdval, dut.npc, dut.ea,
        dut.mem_ea, dut.csr_old, dut.csr_new, dut.trap_target,
        dut.trap_cause, dut.trap_value, dut.booth_product,
        dut.op, dut.f3, dut.f7, dut.rs1, dut.rs2, dut.rd,
        dut.regwe, dut.csrwe, dut.illegal, dut.exc, dut.branch,
        dut.irq, dut.wr_intent, dut.strobe, dut.lane
      };
      if ((^observed) === 1'bx)
        $fatal(1, "X/Z in decode outputs: iteration=%0d insn=%08x pc=%08x",
               iteration, instruction, pc_debug);
      if (trap_taken !== dut.exc)
        $fatal(1, "trap_taken/exc mismatch: iteration=%0d insn=%08x",
               iteration, instruction);
    end
  endtask

  task automatic check_state_known;
    begin
      if ((^{
        dut.mstatus, dut.mie, dut.mtvec, dut.mscratch, dut.mepc,
        dut.mcause, dut.mtval, dut.mcycle, dut.minstret,
        dut.ext_irq_meta, dut.ext_irq_sync
      }) === 1'bx)
        $fatal(1, "X/Z in machine state: iteration=%0d insn=%08x",
               iteration, instruction);
      for (reg_index = 0; reg_index < 32; reg_index = reg_index + 1)
        if ((^dut.x[reg_index]) === 1'bx)
          $fatal(1, "X/Z in x%0d: iteration=%0d insn=%08x",
                 reg_index, iteration, instruction);
      if (dut.x[0] !== 32'b0)
        $fatal(1, "x0 changed: iteration=%0d insn=%08x",
               iteration, instruction);
    end
  endtask

  initial begin
    instruction = 32'h00000013;
    rng_state = 32'hD3C0DE51;
    iteration = 0;
    // Force a real asynchronous reset edge before the first random vector.
    #1 reset_n = 1'b1;
    #1 reset_n = 1'b0;
    #1;

    for (iteration = 0; iteration < 10000; iteration = iteration + 1) begin
      @(negedge clk);
      reset_n = 1'b0;
      rng_state = xorshift32(rng_state);
      instruction = rng_state;
      #1;
      reset_n = 1'b1;
      #1;

      check_known();
      check_state_known();

      fault_before_edge = dut.exc;
      if (fault_before_edge &&
          (dut.regwe !== 1'b0 || dut.csrwe !== 1'b0 || dmem_wstrb !== 4'b0000))
        $fatal(1,
          "faulting/illegal instruction produced side effect: iteration=%0d insn=%08x rdwe=%b csrwe=%b wstrb=%b",
          iteration, instruction, dut.regwe, dut.csrwe, dmem_wstrb);

      @(posedge clk);
      #1;
      check_state_known();
    end

    $display("PASS: 10,000 deterministic random 32-bit instruction decodes; no X/Z propagation or fault side effects");
    $finish;
  end
endmodule
