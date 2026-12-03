#!/usr/bin/env python3
"""Compare the DUT's RV32I/M arithmetic prefix against Sail via RVFI-DII.

Scope is intentionally narrow: the first 23 events in tb_top are sequential
integer ALU and RV32M operations. No memory, CSR, branch, trap, or interrupt
semantics are claimed by this tandem check. Sail runs from its RV32 DII entry
point (0x80000000); PC is checked as a sequential relative stream because the
DUT smoke program starts at zero.
"""
import argparse
import csv
import os
import socket
import struct
import subprocess
import sys
import tempfile
import time
from pathlib import Path

PREFIX_EVENTS = 23
SAIL_VERSION = "0.13.1"
PACKET_BYTES = 88  # RVFI-DII v1 execution packet: 704 bits
MASK64 = (1 << 64) - 1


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


def load_prefix(path):
    with path.open(newline="") as f:
        rows = list(csv.DictReader(f))
    if len(rows) < PREFIX_EVENTS:
        raise AssertionError(f"trace has {len(rows)} events; need at least {PREFIX_EVENTS}")
    selected = rows[:PREFIX_EVENTS]
    for i, row in enumerate(selected):
        if int(row["event_seq"]) != i:
            raise AssertionError(f"trace event sequence breaks at row {i}")
        if int(row["trap"]) != 0:
            raise AssertionError(f"unexpected DUT trap in arithmetic prefix at row {i}")
        if int(row["rd_write"]) != 1:
            raise AssertionError(f"expected a nonzero destination write at row {i}")
        pc = int(row["pc"], 16)
        next_pc = int(row["next_pc"], 16)
        if next_pc != ((pc + 4) & 0xffffffff):
            raise AssertionError(f"DUT prefix is not sequential at row {i}: pc={pc:#x}, next_pc={next_pc:#x}")
    return selected


def sail_version_and_isa(binary):
    version = subprocess.run([str(binary), "--version"], check=True,
                             text=True, capture_output=True).stdout.strip()
    if version != SAIL_VERSION:
        raise RuntimeError(f"expected pinned Sail {SAIL_VERSION}, got {version!r}")
    isa = subprocess.run([str(binary), "--rv32", "--print-isa-string"],
                         check=True, text=True, capture_output=True).stdout.strip()
    # All instructions in this prefix include the M extension.
    if "rv32" not in isa.lower() or "m" not in isa.lower():
        raise RuntimeError(f"Sail RV32 configuration does not advertise M: {isa!r}")
    return version, isa


def run_dii(binary, rows, log_path):
    # Reserve an ephemeral loopback port, then let Sail bind it.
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

            previous_order = None
            for index, row in enumerate(rows):
                insn = int(row["insn"], 16)
                # RVFI-DII instruction packet: cmd=1, time=0, insn in bits 31:0.
                command = (1 << 48) | insn
                client.sendall(struct.pack("<Q", command))
                response = recv_exact(client, PACKET_BYTES)
                packet = int.from_bytes(response, "little")

                order = field(packet, 0, 64)
                sail_insn = field(packet, 192, 64)
                trap = field(packet, 680, 8)
                rd_addr = field(packet, 672, 8)
                rd_wdata = field(packet, 384, 64)
                pc_rdata = field(packet, 64, 64)
                pc_wdata = field(packet, 128, 64)

                expected_insn = insn
                expected_rd = (insn >> 7) & 0x1f
                expected_value = int(row["rd_value"], 16)
                expected_pc_rdata = 0x80000000 + 4 * index
                expected_pc_wdata = expected_pc_rdata + 4

                checks = [
                    ("instruction", sail_insn, expected_insn),
                    ("trap", trap, 0),
                    ("rd address", rd_addr, expected_rd),
                    ("rd value", rd_wdata, expected_value),
                    ("PC before", pc_rdata, expected_pc_rdata),
                    ("PC after", pc_wdata, expected_pc_wdata),
                ]
                for name, actual, expected in checks:
                    if actual != expected:
                        raise AssertionError(
                            f"Sail/DUT mismatch at event {index} ({name}): "
                            f"Sail=0x{actual:x}, DUT/reference=0x{expected:x}, insn=0x{insn:08x}"
                        )
                if previous_order is not None and order != previous_order + 1:
                    raise AssertionError(
                        f"Sail RVFI order discontinuity at event {index}: "
                        f"previous={previous_order}, current={order}"
                    )
                previous_order = order

            # EOF is the documented DII end-of-stream signal; it lets Sail exit cleanly.
            client.shutdown(socket.SHUT_WR)
            client.close()
            client = None
            status = proc.wait(timeout=20)
            if status != 0:
                raise RuntimeError(f"Sail exited with status {status}; see {log_path}")
            return previous_order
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

    rows = load_prefix(args.trace)
    version, isa = sail_version_and_isa(args.sail_binary)
    last_order = run_dii(args.sail_binary, rows, args.sail_log)
    print(f"PASS: Sail {version} ({isa}) accepted {len(rows)} RVFI-DII instructions")
    print("PASS: all instruction words, trap flags, destination addresses/values, and sequential PCs matched")
    print(f"PASS: Sail RVFI order advanced monotonically through order {last_order}")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"FAIL: Sail RVFI-DII differential check: {exc}", file=sys.stderr)
        sys.exit(1)
