`timescale 1ns/1ps
// Testbench-only architectural event logger and retirement invariants.
// Event sequence is distinct from minstret: traps create events but do not retire.
module rv32_retirement_trace_monitor #(
  parameter TRACE_PATH = "build/retirement_trace.csv"
)(
  input logic clk,
  input logic reset_n,
  input logic [31:0] pc,
  input logic [31:0] instruction,
  input logic [31:0] next_pc,
  input logic [4:0] rd,
  input logic reg_write_intent,
  input logic [31:0] rd_value,
  input logic trap,
  input logic [31:0] trap_cause,
  input logic [31:0] trap_value,
  input logic [31:0] effective_address,
  input logic [31:0] memory_address,
  input logic [31:0] memory_read_data,
  input logic [31:0] memory_write_data,
  input logic [3:0] memory_write_strobes,
  input logic csr_write,
  input logic [11:0] csr_address,
  input logic [31:0] csr_old_value,
  input logic [31:0] csr_new_value,
  input logic [31:0] mstatus,
  input logic [31:0] mepc,
  input logic [31:0] mcause,
  input logic [31:0] mtval,
  input logic [31:0] retired_count,
  input logic x0_is_zero
);
  integer trace_fd;
  integer event_seq;
  integer expected_retired;
  integer total_retired;
  integer observed_traps;
  logic have_previous_event;
  logic [31:0] previous_next_pc;

  initial begin
    trace_fd = $fopen(TRACE_PATH, "w");
    if (trace_fd == 0) begin
      $display("FAIL: cannot open architectural trace %0s", TRACE_PATH);
      $fatal(1);
    end
    $fdisplay(trace_fd,
      "event_seq,retired_count,pc,insn,next_pc,rd,rd_write,rd_value,trap,trap_cause,trap_value,effective_address,memory_address,memory_read_data,memory_write_data,memory_wstrb,csr_write,csr_address,csr_old,csr_new,mstatus,mepc,mcause,mtval");
    event_seq = 0;
    expected_retired = 0;
    total_retired = 0;
    observed_traps = 0;
    have_previous_event = 0;
    previous_next_pc = 0;
  end

  always @(posedge clk) begin
    if (!reset_n) begin
      // The trap regression intentionally resets the DUT between independent cases.
      // Keep event_seq global, but restart per-reset retirement accounting.
      expected_retired = 0;
      have_previous_event = 0;
    end else begin
      if (have_previous_event && (previous_next_pc !== pc)) begin
        $display("FAIL: control-flow transition mismatch after event %0d expected_pc=%08x actual_pc=%08x",
                 event_seq-1, previous_next_pc, pc);
        $fatal(1);
      end
      if (!x0_is_zero) begin
        $display("FAIL: x0 changed from zero at pc=%08x", pc);
        $fatal(1);
      end
      if (retired_count !== expected_retired[31:0]) begin
        $display("FAIL: retirement count mismatch before edge pc=%08x expected=%0d got=%0d",
                 pc, expected_retired, retired_count);
        $fatal(1);
      end
      if (trap) begin
        observed_traps = observed_traps + 1;
        if (reg_write_intent || csr_write || (memory_write_strobes != 4'b0000)) begin
          $display("FAIL: synchronous trap has ordinary side effects pc=%08x", pc);
          $fatal(1);
        end
      end else begin
        expected_retired = expected_retired + 1;
        total_retired = total_retired + 1;
      end

      $fdisplay(trace_fd,
        "%0d,%0d,%08x,%08x,%08x,%0d,%0d,%08x,%0d,%08x,%08x,%08x,%08x,%08x,%08x,%1x,%0d,%03x,%08x,%08x,%08x,%08x,%08x,%08x",
        event_seq, retired_count, pc, instruction, next_pc, rd,
        (reg_write_intent && (rd != 0)), rd_value,
        trap, trap_cause, trap_value, effective_address, memory_address,
        memory_read_data, memory_write_data, memory_write_strobes,
        csr_write, csr_address, csr_old_value, csr_new_value,
        mstatus, mepc, mcause, mtval);
      event_seq = event_seq + 1;
      previous_next_pc = next_pc;
      have_previous_event = 1;
    end
  end

  final begin
    if (trace_fd != 0) $fclose(trace_fd);
    $display("PASS: retirement monitor recorded %0d events (%0d retired, %0d traps)",
             event_seq, total_retired, observed_traps);
  end
endmodule
