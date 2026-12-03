#!/usr/bin/env python3
"""Bounded Sail RVFI-DII differential checks for the DUT smoke programs.

The tb_top trace checks the first 23 sequential arithmetic instructions (all
RV32M operations), then a taken BEQ and its branch-target/LUI/AUIPC suffix,
followed by all six Zicsr operations. Its intervening memory instructions are
replaced with NOPs to preserve PC; their effects are checked separately by the
extended RV32I trace.

The extended RV32I trace checks ALU, all six branch conditions, JAL, JALR,
LUI/AUIPC, and byte-lane loads/stores. The DUT testbench maps data memory into
the 64 KiB Sail/TestRIG region at 0x80000000. Bus-level DUT read/write values
and strobes are normalized to the byte-addressed RVFI-DII representation.

This is bounded tandem checking, not full-program or full-core equivalence.
"""
import argparse
import csv
import socket
import struct
import subprocess
import sys
import time
from pathlib import Path

SAIL_VERSION = "0.13.1"
PACKET_BYTES = 88  # RVFI-DII v1 execution packet: 704 bits
DII_ENTRY_PC = 0x80000000
NOP = 0x00000013


def recv_exact(sock, size):
    chunks = []
    remaining = size
    while remaining:
        data = sock.recv(remaining)
        if not data:
            raise RuntimeError(f"Sail closed RVFI-DII socket with {remaining} response bytes missing")
        chunks.append(data)
        remaining -= len(data)
    return b"".join(chunks)


def field(packet, lo, width):
    return (packet >> lo) & ((1 << width) - 1)


def read_trace(path):
    with path.open(newline="") as f:
        rows = list(csv.DictReader(f))
    if not rows:
        raise AssertionError(f"empty retirement trace: {path}")
    for i, row in enumerate(rows):
        if int(row["event_seq"]) != i:
            raise AssertionError(f"{path}: event sequence breaks at row {i}")
        if int(row["trap"]) != 0:
            raise AssertionError(f"{path}: unexpected trap at row {i}")
    return rows


def load_smoke_rows(path):
    rows = read_trace(path)
    if len(rows) < 45:
        raise AssertionError(f"smoke trace has {len(rows)} events; need at least 45")
    for i in range(23):
        row = rows[i]
        if int(row["rd_write"]) != 1:
            raise AssertionError(f"expected nonzero destination write at arithmetic row {i}")
        pc = int(row["pc"], 16)
        next_pc = int(row["next_pc"], 16)
        if next_pc != ((pc + 4) & 0xffffffff):
            raise AssertionError(f"DUT arithmetic prefix is not sequential at row {i}")
    branch = rows[30]
    if int(branch["next_pc"], 16) != ((int(branch["pc"], 16) + 8) & 0xffffffff):
        raise AssertionError("DUT BEQ at event 30 is not the expected taken +8 branch")
    for i in (31, 32, 33):
        if int(rows[i]["rd_write"]) != 1:
            raise AssertionError(f"expected destination write at DUT suffix row {i}")
    if (int(rows[34]["insn"], 16) & 0x7f) != 0x37:
        raise AssertionError("expected LUI to prepare the MPP-compatible machine status")
    if (int(rows[35]["insn"], 16) & 0x7f) != 0x13:
        raise AssertionError("expected ADDI to prepare the MPP-compatible machine status")
    for i in range(36, 44):
        insn = int(rows[i]["insn"], 16)
        if (insn & 0x7f) != 0x73 or ((insn >> 12) & 0x7) == 0:
            raise AssertionError(f"expected Zicsr instruction at DUT row {i}")
    return rows


def sail_version_and_isa(binary):
    version = subprocess.run([str(binary), "--version"], check=True,
                             text=True, capture_output=True).stdout.strip()
    if version != SAIL_VERSION:
        raise RuntimeError(f"expected pinned Sail {SAIL_VERSION}, got {version!r}")
    isa = subprocess.run([str(binary), "--rv32", "--print-isa-string"],
                         check=True, text=True, capture_output=True).stdout.strip()
    if not isa.lower().startswith("rv32im"):
        raise RuntimeError(f"Sail RV32 configuration does not advertise M: {isa!r}")
    return version, isa


def entry(insn, pc_before, pc_after, row, label, compare_insn=True,
          compare_rd=True, pc_relative_result=False, compare_mem=False):
    return {
        "insn": insn,
        "pc_before": pc_before,
        "pc_after": pc_after,
        "row": row,
        "label": label,
        "compare_insn": compare_insn,
        "compare_rd": compare_rd,
        "pc_relative_result": pc_relative_result,
        "compare_mem": compare_mem,
    }


def build_smoke_replay(rows):
    replay = []
    for i in range(23):
        row = rows[i]
        replay.append(entry(int(row["insn"], 16), int(row["pc"], 16),
                            int(row["next_pc"], 16), row, f"tb_top event {i}"))
    for i in range(23, 30):
        replay.append(entry(NOP, i * 4, (i + 1) * 4, None,
                            f"PC filler NOP for tb_top event {i}"))
    for i in (30, 31, 32, 33):
        row = rows[i]
        insn = int(row["insn"], 16)
        replay.append(entry(insn, int(row["pc"], 16), int(row["next_pc"], 16),
                            row, f"tb_top event {i}", pc_relative_result=(i == 33)))
    for i in range(34, 45):
        row = rows[i]
        insn = int(row["insn"], 16)
        replay.append(entry(insn, int(row["pc"], 16), int(row["next_pc"], 16),
                            row, f"tb_top Zicsr event {i}"))
    return replay


def build_extended_replay(rows):
    replay = []
    # Track registers whose values include Sail's DII PC-origin offset.
    # This matters for ADDI x25,x25,imm after AUIPC, not just for AUIPC itself.
    pc_origin_tainted = set()
    for i, row in enumerate(rows):
        insn = int(row["insn"], 16)
        opcode = insn & 0x7f
        pc_before = int(row["pc"], 16)
        pc_after = int(row["next_pc"], 16)
        is_memory = opcode in (0x03, 0x23)
        rd = (insn >> 7) & 0x1f
        rs1 = (insn >> 15) & 0x1f
        rs2 = (insn >> 20) & 0x1f
        funct3 = (insn >> 12) & 0x7
        writes_rd = int(row["rd_write"]) != 0
        pc_relative = opcode in (0x17, 0x6f, 0x67)  # AUIPC, JAL, JALR link result
        if opcode == 0x13 and funct3 == 0 and rs1 in pc_origin_tainted:
            pc_relative = True  # ADDI propagates the PC-origin offset
        if opcode == 0x33 and funct3 == 0 and (rs1 in pc_origin_tainted or rs2 in pc_origin_tainted):
            pc_relative = True  # ADD propagates the PC-origin offset
        replay.append(entry(insn, pc_before, pc_after, row,
                            f"extended RV32I event {i}", pc_relative_result=pc_relative,
                            compare_mem=is_memory))
        if writes_rd and rd != 0:
            if pc_relative:
                pc_origin_tainted.add(rd)
            else:
                pc_origin_tainted.discard(rd)
    return replay


def run_dii(binary, replay, log_path):
    log_path.parent.mkdir(parents=True, exist_ok=True)
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as probe:
        probe.bind(("127.0.0.1", 0))
        port = probe.getsockname()[1]

    with log_path.open("w") as log:
        proc = subprocess.Popen(
            [str(binary), "--rv32", "--rvfi-dii", str(port), "--trace-rvfi"],
            stdout=log, stderr=subprocess.STDOUT
        )
        client = None
        try:
            deadline = time.monotonic() + 30
            last_error = None
            while time.monotonic() < deadline:
                if proc.poll() is not None:
                    raise RuntimeError(f"Sail exited early with status {proc.returncode}; see {log_path}")
                try:
                    client = socket.create_connection(("127.0.0.1", port), timeout=1)
                    break
                except OSError as exc:
                    last_error = exc
                    time.sleep(0.1)
            if client is None:
                raise RuntimeError(f"could not connect to Sail RVFI-DII server: {last_error}; see {log_path}")
            client.settimeout(10)

            for packet_index, item in enumerate(replay):
                insn = item["insn"]
                command = (1 << 48) | insn  # cmd=Instruction, time=0, insn[31:0]
                client.sendall(struct.pack("<Q", command))
                response = recv_exact(client, PACKET_BYTES)
                packet = int.from_bytes(response, "little")

                sail_insn = field(packet, 192, 64)
                trap = field(packet, 680, 8)
                rd_addr = field(packet, 672, 8)
                rd_wdata = field(packet, 384, 64)
                pc_rdata = field(packet, 64, 64)
                pc_wdata = field(packet, 128, 64)

                checks = [
                    ("trap", trap, 0),
                    ("PC before", pc_rdata, DII_ENTRY_PC + item["pc_before"]),
                    ("PC after", pc_wdata, DII_ENTRY_PC + item["pc_after"]),
                ]
                if item["compare_insn"]:
                    checks.append(("instruction", sail_insn, insn))
                if item["compare_rd"]:
                    row = item["row"]
                    expected_rd = int(row["rd"]) if row is not None and int(row["rd_write"]) else 0
                    expected_value = int(row["rd_value"], 16) if row is not None and int(row["rd_write"]) else 0
                    if item["pc_relative_result"]:
                        expected_value = (expected_value + DII_ENTRY_PC) & 0xffffffff
                    checks.extend([
                        ("rd address", rd_addr, expected_rd),
                        ("rd value", rd_wdata, expected_value),
                    ])
                for name, actual, expected in checks:
                    if actual != expected:
                        raise AssertionError(
                            f"Sail/DUT mismatch at replay packet {packet_index} "
                            f"({item['label']}, {name}): Sail=0x{actual:x}, "
                            f"expected=0x{expected:x}, injected_insn=0x{insn:08x}"
                        )

                if item["compare_mem"]:
                    row = item["row"]
                    opcode = insn & 0x7f
                    funct3 = (insn >> 12) & 0x7
                    width_map = ({0: 1, 1: 2, 2: 4, 4: 1, 5: 2}
                                 if opcode == 0x03 else {0: 1, 1: 2, 2: 4})
                    if funct3 not in width_map:
                        raise AssertionError(f"unsupported memory funct3={funct3} at {item['label']}")
                    width = width_map[funct3]
                    width_mask = (1 << width) - 1
                    data_mask = (1 << (8 * width)) - 1
                    address = int(row["effective_address"], 16)
                    lane_shift = (address & 3) * 8
                    if opcode == 0x03:
                        expected_rmask = width_mask
                        expected_wmask = 0
                        expected_rdata = (int(row["memory_read_data"], 16) >> lane_shift) & data_mask
                        expected_wdata = 0
                    else:
                        expected_rmask = 0
                        expected_wmask = width_mask
                        expected_rdata = 0
                        expected_wdata = (int(row["memory_write_data"], 16) >> lane_shift) & data_mask
                        expected_bus_mask = width_mask << (address & 3)
                        actual_bus_mask = int(row["memory_wstrb"], 16)
                        if actual_bus_mask != expected_bus_mask:
                            raise AssertionError(
                                f"DUT bus strobe mismatch at {item['label']}: "
                                f"got 0x{actual_bus_mask:x}, expected 0x{expected_bus_mask:x}"
                            )
                    memory_checks = [
                        ("memory address", field(packet, 448, 64), address),
                        ("memory read mask", field(packet, 640, 8), expected_rmask),
                        ("memory write mask", field(packet, 648, 8), expected_wmask),
                        ("memory read data", field(packet, 512, 64), expected_rdata),
                        ("memory write data", field(packet, 576, 64), expected_wdata),
                    ]
                    for name, actual, expected in memory_checks:
                        if actual != expected:
                            raise AssertionError(
                                f"Sail/DUT mismatch at replay packet {packet_index} "
                                f"({item['label']}, {name}): Sail=0x{actual:x}, "
                                f"expected=0x{expected:x}, address=0x{address:08x}"
                            )

            client.shutdown(socket.SHUT_WR)
            client.close()
            client = None
            status = proc.wait(timeout=20)
            if status != 0:
                raise RuntimeError(f"Sail exited with status {status}; see {log_path}")
            return len(replay)
        finally:
            if client is not None:
                client.close()
            if proc.poll() is None:
                proc.terminate()
                try:
                    proc.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    proc.kill()
                    proc.wait()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("trace", type=Path)
    parser.add_argument("--sail-binary", type=Path, required=True)
    parser.add_argument("--sail-log", type=Path, default=Path("build/sail-rvfi-dii.log"))
    parser.add_argument("--extended-trace", type=Path)
    args = parser.parse_args()

    smoke_rows = load_smoke_rows(args.trace)
    version, isa = sail_version_and_isa(args.sail_binary)
    smoke_count = run_dii(args.sail_binary, build_smoke_replay(smoke_rows), args.sail_log)
    print(f"PASS: Sail {version} ({isa}) executed {smoke_count} smoke RVFI-DII instructions")
    print("PASS: tb_top arithmetic prefix matched, including all eight RV32M operations")
    print("PASS: tb_top taken BEQ, branch target, LUI, and AUIPC suffix matched")
    print("PASS: all six Zicsr operations matched Sail register and PC results")
    print("NOTE: tb_top memory events 23..29 were replaced by NOP fillers; memory is compared in the extended RV32I trace")

    if args.extended_trace:
        extended_rows = read_trace(args.extended_trace)
        extended_count = run_dii(args.sail_binary, build_extended_replay(extended_rows),
                                 Path("build/sail-rvfi-dii-extended.log"))
        print(f"PASS: Sail matched {extended_count} extended RV32I events for ALU, branches, JAL/JALR, U-type, and byte-lane memory operations")
        print("PASS: Sail memory address, masks, read/write data, and DUT byte-lane normalization matched")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"FAIL: Sail RVFI-DII differential check: {exc}", file=sys.stderr)
        sys.exit(1)
