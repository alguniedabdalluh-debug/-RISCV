#!/usr/bin/env python3
"""Bounded Sail RVFI-DII differential check for the DUT smoke program.

The first 23 DUT events are replayed exactly (RV32I integer ALU + all RV32M).
For the control-flow suffix, DUT events 23..29 are replaced by NOPs solely to
preserve the PC position: those memory instructions do not produce operands
used by the later BEQ/LUI/AUIPC checks. The taken BEQ and rows 32..34 are then
compared against the corresponding DUT trace events.

This is not full-program tandem verification. Loads/stores, CSR, traps,
interrupts, JAL/JALR, and random programs remain outside this check.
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


def load_rows(path):
    with path.open(newline="") as f:
        rows = list(csv.DictReader(f))
    if len(rows) < 35:
        raise AssertionError(f"trace has {len(rows)} events; need at least 35")
    # Check trace indexing and traps for every DUT event used in this bounded replay.
    selected_indices = list(range(23)) + [30, 31, 32, 33]
    for i in selected_indices:
        row = rows[i]
        if int(row["event_seq"]) != i:
            raise AssertionError(f"trace event sequence breaks at row {i}")
        if int(row["trap"]) != 0:
            raise AssertionError(f"unexpected DUT trap in compared event {i}")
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
        row = rows[i]
        if int(row["rd_write"]) != 1:
            raise AssertionError(f"expected destination write at DUT suffix row {i}")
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


def build_replay(rows):
    replay = []
    # Exact DUT instruction stream: ADDI/ALU and all eight RV32M operations.
    for i in range(23):
        replay.append((int(rows[i]["insn"], 16), rows[i], i, f"DUT event {i}", False))
    # Preserve the PC position while intentionally bypassing memory instructions.
    for i in range(23, 30):
        replay.append((NOP, None, i, f"PC filler NOP for DUT event {i}", False))
    # Compare the taken branch, the branch target instruction, LUI, and AUIPC.
    for i in (30, 31, 32, 33):
        replay.append((int(rows[i]["insn"], 16), rows[i], i, f"DUT event {i}", i == 33))
    return replay


def run_dii(binary, replay, log_path):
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

            for packet_index, (insn, dut_row, pc_word_index, label, auipc_adjust) in enumerate(replay):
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

                expected_pc_rdata = DII_ENTRY_PC + (4 * pc_word_index if dut_row is None else int(dut_row["pc"], 16))
                if dut_row is None:
                    expected_pc_wdata = expected_pc_rdata + 4
                    expected_rd = 0
                    expected_value = 0
                else:
                    expected_pc_wdata = DII_ENTRY_PC + int(dut_row["next_pc"], 16)
                    expected_rd = int(dut_row["rd"]) if int(dut_row["rd_write"]) else 0
                    expected_value = int(dut_row["rd_value"], 16)
                    # AUIPC is PC-relative; the DII model starts 0x80000000 above
                    # the DUT's reset PC, so the architectural result differs by
                    # precisely that documented origin offset.
                    if auipc_adjust:
                        expected_value = (expected_value + DII_ENTRY_PC) & 0xffffffff

                checks = [
                    ("instruction", sail_insn, insn),
                    ("trap", trap, 0),
                    ("rd address", rd_addr, expected_rd),
                    ("rd value", rd_wdata, expected_value),
                    ("PC before", pc_rdata, expected_pc_rdata),
                    ("PC after", pc_wdata, expected_pc_wdata),
                ]
                for name, actual, expected in checks:
                    if actual != expected:
                        raise AssertionError(
                            f"Sail/DUT mismatch at replay packet {packet_index} ({label}, {name}): "
                            f"Sail=0x{actual:x}, expected=0x{expected:x}, insn=0x{insn:08x}"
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
    args = parser.parse_args()

    rows = load_rows(args.trace)
    replay = build_replay(rows)
    version, isa = sail_version_and_isa(args.sail_binary)
    count = run_dii(args.sail_binary, replay, args.sail_log)
    print(f"PASS: Sail {version} ({isa}) executed {count} RVFI-DII instructions")
    print("PASS: first 23 DUT arithmetic events matched, including all eight RV32M operations")
    print("PASS: taken BEQ, branch target, LUI, and AUIPC suffix matched with documented PC-origin normalization")
    print("NOTE: DUT memory events 23..29 were replaced by NOP fillers; no load/store comparison is claimed")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"FAIL: Sail RVFI-DII differential check: {exc}", file=sys.stderr)
        sys.exit(1)
