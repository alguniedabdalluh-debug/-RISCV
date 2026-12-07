#!/usr/bin/env python3
"""Direct DUT/Sail RVFI-DII tandem test.

Unlike sail_rvfi_dii_check.py, this script sends each instruction packet to the
DUT socket endpoint and Sail concurrently. The DUT itself consumes the injected
instruction and returns its own 88-byte execution packet.
"""
import argparse
import socket
import struct
import subprocess
import sys
import time
import random
from pathlib import Path

SAIL_VERSION = "0.13.1"
PACKET_BYTES = 88
NOP = 0x00000013
DII_ENTRY_PC = 0x80000000


def field(packet, lo, width):
    return (packet >> lo) & ((1 << width) - 1)


def recv_exact(sock, size):
    chunks = []
    remaining = size
    while remaining:
        data = sock.recv(remaining)
        if not data:
            raise RuntimeError(f"peer closed with {remaining} response bytes missing")
        chunks.append(data)
        remaining -= len(data)
    return b"".join(chunks)


def free_port():
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.bind(("127.0.0.1", 0))
        return sock.getsockname()[1]


def connect_retry(port, proc, label, timeout=45):
    deadline = time.monotonic() + timeout
    last_error = None
    while time.monotonic() < deadline:
        if proc.poll() is not None:
            raise RuntimeError(f"{label} exited early with status {proc.returncode}")
        try:
            sock = socket.create_connection(("127.0.0.1", port), timeout=1)
            sock.settimeout(10)
            return sock
        except OSError as exc:
            last_error = exc
            time.sleep(0.1)
    raise RuntimeError(f"could not connect to {label}: {last_error}")


def start_process(command, log_path):
    log_path.parent.mkdir(parents=True, exist_ok=True)
    log = log_path.open("w")
    proc = subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT)
    return proc, log


def command_packet(insn=0, command=1):
    # RVFI-DII instruction packet: insn[31:0], time[47:32], cmd[55:48], pad[63:56].
    return struct.pack("<Q", ((command & 0xff) << 48) | (insn & 0xffffffff))


def send_end_of_trace(sock):
    # EndOfTrace is a DUT reset command. Sail 0.13.1's DII adapter resets its
    # PC to zero on this command, whereas TestRIG requires 0x80000000. The
    # reset probe therefore compares a DUT EndOfTrace reset with a fresh Sail
    # process rather than relying on Sail's differing reset-vector behavior.
    sock.sendall(command_packet(0, 0))


def enc_r(f7, rs2, rs1, f3, rd, opcode=0x33):
    return ((f7 & 0x7f) << 25) | ((rs2 & 31) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((rd & 31) << 7) | (opcode & 0x7f)


def enc_i(imm, rs1, f3, rd, opcode=0x13):
    return ((imm & 0xfff) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((rd & 31) << 7) | (opcode & 0x7f)


def enc_s(imm, rs2, rs1, f3):
    imm &= 0xfff
    return (((imm >> 5) & 0x7f) << 25) | ((rs2 & 31) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | ((imm & 31) << 7) | 0x23


def enc_b(imm, rs2, rs1, f3):
    imm &= 0x1fff
    return (((imm >> 12) & 1) << 31) | (((imm >> 5) & 0x3f) << 25) | ((rs2 & 31) << 20) | ((rs1 & 31) << 15) | ((f3 & 7) << 12) | (((imm >> 1) & 0xf) << 8) | (((imm >> 11) & 1) << 7) | 0x63


def enc_j(imm, rd):
    imm &= 0x1fffff
    return (((imm >> 20) & 1) << 31) | (((imm >> 1) & 0x3ff) << 21) | (((imm >> 11) & 1) << 20) | (((imm >> 12) & 0xff) << 12) | ((rd & 31) << 7) | 0x6f


def enc_lui(rd, imm20):
    return ((imm20 & 0xfffff) << 12) | ((rd & 31) << 7) | 0x37


def enc_csr(csr, rs1_zimm, f3, rd):
    return ((csr & 0xfff) << 20) | ((rs1_zimm & 31) << 15) | ((f3 & 7) << 12) | ((rd & 31) << 7) | 0x73


def build_program(hex_path):
    words = []
    for line_no, line in enumerate(hex_path.read_text().splitlines(), 1):
        token = line.strip().split("#", 1)[0]
        if not token:
            continue
        if len(token) != 8:
            raise AssertionError(f"{hex_path}:{line_no}: expected 8 hex digits, got {token!r}")
        words.append(int(token, 16))
    if len(words) != 19:
        raise AssertionError(f"expected 19 demo firmware words, found {len(words)}")

    # All eight RV32M operations using known values x1=5, x2=7, x3=12.
    words.extend([
        enc_r(1, 2, 1, 0, 13),  # MUL
        enc_r(1, 2, 1, 1, 14),  # MULH
        enc_r(1, 2, 1, 2, 15),  # MULHSU
        enc_r(1, 2, 1, 3, 16),  # MULHU
        enc_r(1, 2, 3, 4, 17),  # DIV
        enc_r(1, 2, 3, 5, 18),  # DIVU
        enc_r(1, 2, 3, 6, 19),  # REM
        enc_r(1, 2, 3, 7, 20),  # REMU
    ])

    # Signed overflow, divide-by-zero, and high-product corner cases.
    words.extend([
        enc_lui(4, 0x80000),
        enc_i(-1, 0, 0, 5),
        enc_r(1, 5, 4, 0, 30),  # MUL low
        enc_r(1, 5, 4, 1, 31),  # MULH signed x signed
        enc_r(1, 5, 4, 2, 28),  # MULHSU signed x unsigned
        enc_r(1, 5, 4, 3, 29),  # MULHU unsigned x unsigned
        enc_r(1, 0, 4, 4, 30),  # DIV INT_MIN / 0
        enc_r(1, 0, 4, 6, 31),  # REM INT_MIN % 0
        enc_r(1, 5, 4, 4, 28),  # DIV INT_MIN / -1
        enc_r(1, 5, 4, 6, 29),  # REM INT_MIN % -1
    ])

    # Align machine-mode MPP explicitly before comparing mstatus readback.
    words.extend([
        enc_lui(21, 0x2),
        enc_i(-2048, 21, 0, 21),
        enc_csr(0x300, 21, 1, 0),   # CSRRW x0,mstatus,x21
        enc_csr(0x300, 0, 2, 22),   # CSRRS x22,mstatus,x0
        enc_csr(0x340, 1, 1, 0),    # CSRRW x0,mscratch,x1
        enc_csr(0x340, 0, 2, 23),   # CSRRS x23,mscratch,x0
        enc_csr(0x340, 1, 3, 24),   # CSRRC x24,mscratch,x1
        enc_csr(0x340, 3, 5, 25),   # CSRRWI x25,mscratch,3
        enc_csr(0x340, 2, 6, 26),   # CSRRSI x26,mscratch,2
        enc_csr(0x340, 1, 7, 27),   # CSRRCI x27,mscratch,1
    ])

    # All six branch conditions, both taken and not taken.
    taken = [(0, 1, 1), (1, 1, 2), (4, 1, 2),
             (5, 2, 1), (6, 1, 2), (7, 2, 1)]
    not_taken = [(0, 1, 2), (1, 1, 1), (4, 2, 1),
                 (5, 1, 2), (6, 2, 1), (7, 1, 2)]
    expected_branch_funct3 = {0, 1, 4, 5, 6, 7}
    if ({f3 for f3, _, _ in taken} != expected_branch_funct3
            or {f3 for f3, _, _ in not_taken} != expected_branch_funct3
            or len(taken) != 6 or len(not_taken) != 6):
        raise AssertionError("directed branch matrix must include all six conditions in both outcomes")
    for funct3, rs1, rs2 in taken + not_taken:
        words.append(enc_b(8, rs2, rs1, funct3))
        words.append(NOP)

    # JAL, JALR, LUI, and AUIPC.
    words.extend([
        enc_j(8, 28),
        NOP,
        enc_i(0, 8, 0, 29, 0x67),  # JALR x29,0(x8), returns to DII entry PC
        NOP,
        enc_lui(30, 0x12345),
        (0x1 << 12) | (31 << 7) | 0x17,  # AUIPC x31,0x1
    ])
    # Reproducible randomized register-ALU and memory round-trip stress.
    # The fixed seed makes every failing stream exactly replayable from CI logs.
    stress_seed = 0xD11C0DE
    rng = random.Random(stress_seed)
    destinations = [r for r in range(1, 32)]
    sources = list(range(32))
    r_ops = [
        (0x00, 0), (0x20, 0), (0x00, 1), (0x00, 2), (0x00, 3),
        (0x00, 4), (0x00, 5), (0x20, 5), (0x00, 6), (0x00, 7),
        (0x01, 0), (0x01, 1), (0x01, 2), (0x01, 3),
        (0x01, 4), (0x01, 5), (0x01, 6), (0x01, 7),
    ]
    # Directed coverage guarantees every selected base R-type and I-type
    # ALU operation appears in the direct Sail comparison, independent of the
    # subsequent random draw distribution.
    base_r_ops = [
        (0x00, 0), (0x20, 0), (0x00, 1), (0x00, 2), (0x00, 3),
        (0x00, 4), (0x00, 5), (0x20, 5), (0x00, 6), (0x00, 7),
    ]
    expected_base_r_ops = {
        (0x00, 0), (0x20, 0), (0x00, 1), (0x00, 2), (0x00, 3),
        (0x00, 4), (0x00, 5), (0x20, 5), (0x00, 6), (0x00, 7),
    }
    if set(base_r_ops) != expected_base_r_ops or len(base_r_ops) != 10:
        raise AssertionError(f"base R-type ALU coverage mismatch: {base_r_ops!r}")
    for index, (funct7, funct3) in enumerate(base_r_ops):
        words.append(enc_r(funct7, 2, 1, funct3, 12 + index))

    immediate_ops = [
        (-13, 0, 22), (-13, 2, 23), (-13, 3, 24),
        (-13, 4, 25), (-13, 6, 26), (-13, 7, 27),
        (1, 1, 28), (1, 5, 29), (0x401, 5, 30),
    ]
    expected_immediate_funct3 = {0, 1, 2, 3, 4, 5, 6, 7}
    if {funct3 for _, funct3, _ in immediate_ops} != expected_immediate_funct3 or len(immediate_ops) != 9:
        raise AssertionError(f"base I-type ALU coverage mismatch: {immediate_ops!r}")
    for immediate, funct3, rd in immediate_ops:
        words.append(enc_i(immediate, 1, funct3, rd))

    def append_randomized_alu_stream(stream_rng):
        for _ in range(128):
            rd = stream_rng.choice(destinations)
            rs1 = stream_rng.choice(sources)
            if stream_rng.randrange(3) == 0:
                funct7, funct3 = stream_rng.choice(r_ops)
                rs2 = stream_rng.choice(sources)
                words.append(enc_r(funct7, rs2, rs1, funct3, rd))
            else:
                funct3 = stream_rng.choice((0, 2, 3, 4, 6, 7, 1, 5))
                if funct3 in (1, 5):
                    shamt = stream_rng.randrange(32)
                    immediate = shamt if funct3 == 1 or stream_rng.randrange(2) == 0 else (0x400 | shamt)
                else:
                    immediate = stream_rng.randrange(-2048, 2048)
                words.append(enc_i(immediate, rs1, funct3, rd))

    # Preserve the original first stream and add independent deterministic seeds.
    # Using separate RNGs keeps the existing memory-address/payload stream unchanged.
    randomized_seeds = (stress_seed, 0xA11CE001, 0x5EED1234, 0xC001D00D)
    append_randomized_alu_stream(rng)
    for extra_seed in randomized_seeds[1:]:
        append_randomized_alu_stream(random.Random(extra_seed))
    print(
        f"INFO: DII randomized ALU/M coverage: {128 * len(randomized_seeds)} instructions "
        f"across seeds {[hex(seed) for seed in randomized_seeds]}"
    )

    # Every DII memory transaction writes a distinct deterministic,
    # non-zero 32-bit payload to a unique word. This exercises changing data
    # patterns as well as byte-lane placement; the fixed seed makes failures
    # exactly replayable. Two locations are selected in each half of each page.
    memory_payload_values = set()
    memory_destinations = [r for r in range(1, 31) if r != 22]
    lower_page_offsets = [rng.sample(list(range(0, 2048, 4)), 32) for _ in range(16)]
    upper_page_offsets = [rng.sample(list(range(-2048, 0, 4)), 32) for _ in range(16)]
    memory_probe_words = []
    memory_word_addresses = set()
    covered_pages = set()
    covered_halves = set()
    covered_store_funct3 = set()
    covered_load_funct3 = set()
    covered_sb_lanes = set()
    covered_sh_lanes = set()
    for index in range(1024):
        page = index // 64
        upper_half = ((index // 32) % 2) == 1
        base_page = page + 1 if upper_half else page
        half_slot = index % 32
        store_f3 = index % 3  # SB, SH, SW, evenly distributed
        word_offset = (upper_page_offsets[page] if upper_half else lower_page_offsets[page])[half_slot]
        lane_offset = (
            (index // 3) % 4 if store_f3 == 0 else
            ((index // 3) % 2) * 2 if store_f3 == 1 else 0
        )
        offset = word_offset + lane_offset
        width = 1 << store_f3
        if (not (-2048 <= word_offset <= 2044) or (word_offset & 3) != 0
                or not (-2048 <= offset <= 2047) or (offset & (width - 1)) != 0):
            raise AssertionError(
                f"generated invalid aligned memory offset: word={word_offset}, access={offset}"
            )
        load_f3 = (
            (0 if ((index // 3) % 2 == 0) else 4) if store_f3 == 0 else
            (1 if ((index // 3) % 2 == 0) else 5) if store_f3 == 1 else 2
        )
        rd = rng.choice(memory_destinations)
        payload = rng.getrandbits(32)
        while payload == 0 or payload in memory_payload_values:
            payload = rng.getrandbits(32)
        memory_payload_values.add(payload)
        # Split a full 32-bit value into an exact LUI + sign-extended ADDI pair.
        payload_upper = ((payload + 0x800) >> 12) & 0xfffff
        payload_lower = payload & 0xfff
        words.append(enc_lui(31, payload_upper))
        words.append(enc_i(payload_lower, 31, 0, 31))
        words.append(enc_lui(22, 0x80000 + base_page))
        words.append(enc_s(offset, 31, 22, store_f3))
        words.append(enc_i(offset, 22, load_f3, rd, 0x03))
        memory_probe_words.append((base_page, word_offset))

        effective_word_address = base_page * 4096 + word_offset
        effective_access_address = base_page * 4096 + offset
        actual_page = effective_access_address // 4096
        actual_half = (effective_access_address % 4096) // 2048
        memory_word_addresses.add(effective_word_address // 4)
        covered_pages.add(actual_page)
        covered_halves.add(actual_half)
        covered_store_funct3.add(store_f3)
        covered_load_funct3.add(load_f3)
        if store_f3 == 0:
            covered_sb_lanes.add(offset & 3)
        elif store_f3 == 1:
            covered_sh_lanes.add(offset & 3)

    expected_pages = set(range(16))
    if (len(memory_probe_words) != 1024 or len(memory_word_addresses) != 1024
            or len(memory_payload_values) != 1024):
        raise AssertionError(
            "DII stress generator did not produce 1,024 unique words and payloads"
        )
    if covered_pages != expected_pages or covered_halves != {0, 1}:
        raise AssertionError(
            f"DII memory page/half coverage incomplete: pages={sorted(covered_pages)}, "
            f"halves={sorted(covered_halves)}"
        )
    if covered_store_funct3 != {0, 1, 2} or covered_load_funct3 != {0, 1, 2, 4, 5}:
        raise AssertionError(
            f"DII load/store coverage incomplete: stores={sorted(covered_store_funct3)}, "
            f"loads={sorted(covered_load_funct3)}"
        )
    if covered_sb_lanes != {0, 1, 2, 3} or covered_sh_lanes != {0, 2}:
        raise AssertionError(
            f"DII lane coverage incomplete: SB={sorted(covered_sb_lanes)}, "
            f"SH={sorted(covered_sh_lanes)}"
        )
    print(
        "INFO: DII memory coverage: 16/16 pages, both halves, 1,024 unique word addresses, "
        "SB lanes 0-3, SH lanes 0/2, 1,024 distinct non-zero 32-bit payloads, "
        "SB/SH/SW stores and LB/LBU/LH/LHU/LW loads"
    )

    # Randomized branch differential campaign. Each operand pair is tested
    # with all six branch conditions; BEQ/BNE, BLT/BGE, and BLTU/BGEU are
    # complementary, so every pair contributes taken and not-taken coverage.
    branch_rng = random.Random(0xB16B00B5)
    branch_conditions = (0, 1, 4, 5, 6, 7)
    branch_taken = {funct3: 0 for funct3 in branch_conditions}
    branch_not_taken = {funct3: 0 for funct3 in branch_conditions}
    branch_boundaries = [
        (0x00000000, 0x00000000),
        (0x00000000, 0xFFFFFFFF),
        (0xFFFFFFFF, 0x00000000),
        (0x80000000, 0x7FFFFFFF),
        (0x7FFFFFFF, 0x80000000),
        (0x80000000, 0x80000000),
        (0x7FFFFFFF, 0x7FFFFFFF),
        (0xFFFFFFFF, 0xFFFFFFFF),
        (0x00000001, 0x00000000),
        (0x00000000, 0x00000001),
    ]
    for pair_index in range(2048):
        if pair_index < len(branch_boundaries):
            branch_a, branch_b = branch_boundaries[pair_index]
        else:
            branch_a = branch_rng.getrandbits(32)
            branch_b = branch_rng.getrandbits(32)

        for reg, value in ((1, branch_a), (2, branch_b)):
            upper = ((value + 0x800) >> 12) & 0xfffff
            lower = value & 0xfff
            words.append(enc_lui(reg, upper))
            words.append(enc_i(lower, reg, 0, reg))

        signed_a = branch_a if branch_a < 0x80000000 else branch_a - 0x100000000
        signed_b = branch_b if branch_b < 0x80000000 else branch_b - 0x100000000
        for funct3 in branch_conditions:
            if funct3 == 0:
                taken_branch = branch_a == branch_b
            elif funct3 == 1:
                taken_branch = branch_a != branch_b
            elif funct3 == 4:
                taken_branch = signed_a < signed_b
            elif funct3 == 5:
                taken_branch = signed_a >= signed_b
            elif funct3 == 6:
                taken_branch = branch_a < branch_b
            else:
                taken_branch = branch_a >= branch_b
            if taken_branch:
                branch_taken[funct3] += 1
            else:
                branch_not_taken[funct3] += 1
            words.append(enc_b(8, 2, 1, funct3))

    if any(branch_taken[f3] == 0 or branch_not_taken[f3] == 0
           for f3 in branch_conditions):
        raise AssertionError(
            f"incomplete randomized branch outcome coverage: taken={branch_taken}, "
            f"not_taken={branch_not_taken}"
        )
    print(
        "INFO: DII randomized branch coverage: 2,048 operand pairs x six conditions; "
        f"taken={branch_taken}, not_taken={branch_not_taken}"
    )

    # Directed JALR bit-zero clearing and negative JAL immediate checks.
    words.extend([
        enc_lui(8, 0x80000),
        enc_i(1, 8, 0, 8),                 # x8 = 0x80000001
        enc_i(0, 8, 0, 29, 0x67),          # JALR clears bit 0 -> 0x80000000
        enc_j(-4, 0),                     # negative JAL target -> 0x7FFFFFFC
        enc_i(1, 0, 0, 1),               # x1 = 1
        enc_b(-4, 1, 1, 0),               # taken negative branch, PC -= 4
    ])

    # Synchronous exception and MRET campaign. The direct DII endpoint
    # executes each handler instruction at the architectural mtvec address.
    # Data misalignment is intentionally excluded from Sail tandem comparison:
    # the RISC-V execution environment may either complete such accesses or
    # raise an address-misaligned exception. The DUT's chosen trap policy is
    # verified independently in tb_trap_csr.sv. Instruction-address alignment,
    # illegal instructions, EBREAK, ECALL, and MRET are compared directly.
    words.extend([
        enc_lui(8, 0x80000),
        enc_i(0x100, 8, 0, 9),               # mtvec base = 0x80000100
        enc_csr(0x305, 9, 1, 0),             # CSRRW x0,mtvec,x9
        enc_j(2, 0),                         # misaligned JAL target -> cause 0
        enc_csr(0x342, 0, 2, 12),             # read mcause
        enc_csr(0x343, 0, 2, 13),             # read mtval
        enc_csr(0x341, 0, 2, 14),             # read mepc
        0x30200073,                          # MRET
        enc_i(42, 0, 0, 15),                 # continue at faulting PC
        0xffffffff,                          # unsupported opcode -> cause 2
        enc_csr(0x342, 0, 2, 16),             # read mcause
        enc_csr(0x343, 0, 2, 17),             # read mtval
        0x30200073,                          # MRET
        enc_i(99, 0, 0, 18),
        0x00100073,                          # EBREAK -> cause 3
        enc_csr(0x342, 0, 2, 19),             # read mcause
        enc_csr(0x341, 0, 2, 20),             # read mepc
        0x30200073,                          # MRET
        enc_i(123, 0, 0, 21),
        0x00000073,                          # ECALL from M-mode -> cause 11
        enc_csr(0x342, 0, 2, 22),             # read mcause
        enc_csr(0x343, 0, 2, 23),             # read mtval
        0x30200073,                          # MRET
        enc_i(77, 0, 0, 24),
    ])

    # Final directed corpus guard: prove the constructed Sail/DUT stream
    # contains every one of the 53 selected instruction mnemonics. This checks
    # actual machine-code encodings in the generated instruction list, not only
    # the separate CSV specification.
    opcode = lambda word: word & 0x7f
    funct3 = lambda word: (word >> 12) & 7
    funct7 = lambda word: (word >> 25) & 0x7f
    selected_r = {
        (0x00, 0), (0x20, 0), (0x00, 1), (0x00, 2), (0x00, 3),
        (0x00, 4), (0x00, 5), (0x20, 5), (0x00, 6), (0x00, 7),
    }
    observed_r = {
        (funct7(word), funct3(word)) for word in words
        if opcode(word) == 0x33 and funct7(word) != 0x01
    }
    missing_r = selected_r - observed_r

    ordinary_i = {0, 2, 3, 4, 6, 7}
    observed_ordinary_i = {
        funct3(word) for word in words
        if opcode(word) == 0x13 and funct3(word) in ordinary_i
    }
    shift_encodings = {
        (funct3(word), funct7(word)) for word in words
        if opcode(word) == 0x13 and funct3(word) in (1, 5)
    }
    expected_shift_encodings = {(1, 0), (5, 0), (5, 0x20)}
    missing_i = ordinary_i - observed_ordinary_i
    missing_shifts = expected_shift_encodings - shift_encodings

    observed_loads = {
        funct3(word) for word in words if opcode(word) == 0x03
    }
    observed_stores = {
        funct3(word) for word in words if opcode(word) == 0x23
    }
    observed_branches = {
        funct3(word) for word in words if opcode(word) == 0x63
    }
    observed_m = {
        funct3(word) for word in words
        if opcode(word) == 0x33 and funct7(word) == 0x01
    }
    observed_csr = {
        funct3(word) for word in words
        if opcode(word) == 0x73 and funct3(word) != 0
    }
    missing_groups = {
        "loads": {0, 1, 2, 4, 5} - observed_loads,
        "stores": {0, 1, 2} - observed_stores,
        "branches": {0, 1, 4, 5, 6, 7} - observed_branches,
        "RV32M": set(range(8)) - observed_m,
        "Zicsr": {1, 2, 3, 5, 6, 7} - observed_csr,
    }
    missing_groups = {name: sorted(values) for name, values in missing_groups.items() if values}
    missing_other = {
        name: not any(opcode(word) == op for word in words)
        for name, op in (("JAL", 0x6f), ("JALR", 0x67), ("LUI", 0x37),
                         ("AUIPC", 0x17), ("ECALL", 0x73), ("EBREAK", 0x73))
    }
    missing_other["ECALL"] |= 0x00000073 not in words
    missing_other["EBREAK"] |= 0x00100073 not in words
    missing_other = sorted(name for name, absent in missing_other.items() if absent)

    if missing_r or missing_i or missing_shifts or missing_groups or missing_other:
        raise AssertionError(
            "direct DII corpus does not cover the exact selected ISA profile: "
            f"R={sorted(missing_r)}, I={sorted(missing_i)}, "
            f"shifts={sorted(missing_shifts)}, groups={missing_groups}, "
            f"other={missing_other}"
        )
    print(
        "PASS: direct DII generated corpus contains all 53 selected instruction encodings "
        "(39 RV32I, 8 RV32M, 6 Zicsr); MRET is tested separately"
    )

    print(f"INFO: deterministic DII stress seed=0x{stress_seed:08x}; "
          "19 directed RV32I register/immediate ALU operations, 512 randomized ALU/M instructions "
          "across four fixed seeds, 1,024 memory round trips with distinct payloads across all "
          "16 pages and both halves, 2,048 random operand pairs across six branch conditions, "
          "and four Sail-comparable synchronous trap/MRET cases")
    return words, memory_probe_words


def uses_rs1(insn):
    opcode = insn & 0x7f
    funct3 = (insn >> 12) & 7
    if opcode in (0x33, 0x13, 0x03, 0x23, 0x63, 0x67):
        return True
    return opcode == 0x73 and funct3 != 0 and (funct3 & 4) == 0


def uses_rs2(insn):
    return (insn & 0x7f) in (0x33, 0x23, 0x63)


def compare_packets(sail_bytes, dut_bytes, insn, label):
    sail = int.from_bytes(sail_bytes, "little")
    dut = int.from_bytes(dut_bytes, "little")
    common = [
        ("pc_rdata", 64, 64),
        ("pc_wdata", 128, 64),
        ("insn", 192, 64),
        ("rd_data", 384, 64),
        ("mem_addr", 448, 64),
        ("mem_rdata", 512, 64),
        ("mem_wdata", 576, 64),
        ("mem_rmask", 640, 8),
        ("mem_wmask", 648, 8),
        ("rd_addr", 672, 8),
        ("trap", 680, 8),
        ("halt", 688, 8),
        ("intr", 696, 8),
    ]
    # Sail 0.13.1's current DII v1 path does not populate rs1/rs2 data
    # fields. Validate DUT source fields against an independent register
    # scoreboard in send_sequence() instead of comparing them to Sail zeros.

    for name, lo, width in common:
        left = field(sail, lo, width)
        right = field(dut, lo, width)
        if left != right:
            raise AssertionError(
                f"{label}: {name} mismatch for 0x{insn:08x}: "
                f"Sail=0x{left:x}, DUT=0x{right:x}"
            )


def send_sequence(dut_sock, sail_sock, words, label):
    registers = [0] * 32
    for index, insn in enumerate(words):
        packet = command_packet(insn, 1)
        dut_sock.sendall(packet)
        sail_sock.sendall(packet)
        sail_response = recv_exact(sail_sock, PACKET_BYTES)
        dut_response = recv_exact(dut_sock, PACKET_BYTES)
        compare_packets(sail_response, dut_response, insn, f"{label}[{index}]")

        # Sail 0.13.1 does not currently fill the DII v1 source-register fields.
        # Check the DUT's source addresses/data against values committed from
        # Sail's independently checked rd result on preceding instructions.
        dut_packet = int.from_bytes(dut_response, "little")
        sail_packet = int.from_bytes(sail_response, "little")
        if uses_rs1(insn):
            rs1 = (insn >> 15) & 31
            actual_addr = field(dut_packet, 656, 8)
            actual_data = field(dut_packet, 256, 64)
            if actual_addr != rs1 or actual_data != registers[rs1]:
                raise AssertionError(
                    f"{label}[{index}]: DUT rs1 mismatch: addr={actual_addr}, "
                    f"data=0x{actual_data:x}, expected x{rs1}=0x{registers[rs1]:x}"
                )
        if uses_rs2(insn):
            rs2 = (insn >> 20) & 31
            actual_addr = field(dut_packet, 664, 8)
            actual_data = field(dut_packet, 320, 64)
            if actual_addr != rs2 or actual_data != registers[rs2]:
                raise AssertionError(
                    f"{label}[{index}]: DUT rs2 mismatch: addr={actual_addr}, "
                    f"data=0x{actual_data:x}, expected x{rs2}=0x{registers[rs2]:x}"
                )

        # Sail 0.13.1 initializes but does not populate rvfi_order in its DII v1
        # path. The DUT endpoint must still report its own post-retirement order.
        actual_order = field(dut_packet, 0, 64)
        if actual_order != index + 1:
            raise AssertionError(
                f"{label}[{index}]: DUT order={actual_order}, expected={index + 1}"
            )
        rd = field(sail_packet, 672, 8)
        rd_value = field(sail_packet, 384, 64)
        if rd != 0:
            registers[rd] = rd_value & 0xffffffff
        registers[0] = 0
    print(f"PASS: direct DUT/Sail tandem matched {len(words)} {label} instructions")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--sail-binary", type=Path, required=True)
    parser.add_argument("--dut-binary", type=Path, required=True)
    parser.add_argument("--firmware", type=Path, default=Path("firmware/demo.hex"))
    parser.add_argument("--log-dir", type=Path, default=Path("build/dii"))
    args = parser.parse_args()

    version = subprocess.run([str(args.sail_binary), "--version"], check=True,
                              text=True, capture_output=True).stdout.strip()
    if version != SAIL_VERSION:
        raise RuntimeError(f"expected Sail {SAIL_VERSION}, got {version!r}")

    config_override = Path(__file__).resolve().with_name(
        "sail_rv32im_ialign32_override.json"
    )
    if not config_override.is_file():
        raise RuntimeError(f"missing Sail configuration override: {config_override}")
    sail_config_args = ["--config-override", str(config_override)]
    isa = subprocess.run(
        [str(args.sail_binary), "--rv32", *sail_config_args, "--print-isa-string"],
        check=True, text=True, capture_output=True
    ).stdout.strip()
    base_isa = isa.lower().split("_", 1)[0]
    if (not base_isa.startswith("rv32im") or "c" in base_isa[4:]
            or "zicsr" not in isa.lower()):
        raise RuntimeError(
            "Sail must advertise RV32IM+Zicsr with C disabled (IALIGN=32); "
            f"got {isa!r}"
        )
    print(f"INFO: Sail {version} configured as {isa}; compressed extensions disabled")

    args.log_dir.mkdir(parents=True, exist_ok=True)
    sail_port, dut_port = free_port(), free_port()
    while dut_port == sail_port:
        dut_port = free_port()

    sail_proc, sail_log = start_process(
        [str(args.sail_binary), "--rv32", *sail_config_args, "--rvfi-dii", str(sail_port), "--trace-rvfi"],
        args.log_dir / "sail-dii.log"
    )
    dut_proc, dut_log = start_process(
        [str(args.dut_binary), str(dut_port)],
        args.log_dir / "dut-dii.log"
    )
    dut_sock = sail_sock = None
    try:
        sail_sock = connect_retry(sail_port, sail_proc, "Sail DII server")
        dut_sock = connect_retry(dut_port, dut_proc, "DUT DII server")

        # Both endpoints start at the required DII entry PC 0x80000000.
        program, memory_probe_words = build_program(args.firmware)
        send_sequence(dut_sock, sail_sock, program, "directed-RV32IM-Zicsr")

        # EndOfTrace must clear PC, GPRs, CSRs, and the full 64 KiB data RAM.
        # Sail 0.13.1's own EndOfTrace PC reset differs, so restart Sail to its
        # known initial DII state while resetting the DUT through its DII socket.
        send_end_of_trace(dut_sock)
        sail_sock.close()
        sail_sock = None
        if sail_proc.poll() is None:
            sail_proc.terminate()
            sail_proc.wait(timeout=5)
        sail_log.close()
        sail_port = free_port()
        sail_proc, sail_log = start_process(
            [str(args.sail_binary), "--rv32", *sail_config_args, "--rvfi-dii", str(sail_port), "--trace-rvfi"],
            args.log_dir / "sail-dii-reset-probe.log"
        )
        sail_sock = connect_retry(sail_port, sail_proc, "fresh Sail DII server")
        reset_probe = [
            enc_lui(8, 0x80000),
            enc_i(0, 8, 2, 28, 0x03),        # First RAM word must be zero.
            enc_i(64, 8, 2, 28, 0x03),       # Demo firmware word 16 must be zero.
            enc_lui(8, 0x80010),
            enc_i(-4, 8, 0, 8),              # x8 = 0x8000FFFC.
            enc_i(0, 8, 2, 28, 0x03),        # Final RAM word must be zero.
        ]
        for base_page, word_offset in memory_probe_words:
            reset_probe.append(enc_lui(8, 0x80000 + base_page))
            reset_probe.append(enc_i(word_offset, 8, 2, 28, 0x03))
        reset_probe.extend([
            enc_csr(0x340, 0, 2, 29),         # CSRRS x29,mscratch,x0 -> zero
            enc_r(0, 2, 1, 0, 30),            # ADD x30,x1,x2 -> zero after reset
            enc_r(0, 0, 31, 0, 29),           # ADD x29,x31,x0 -> zero after reset
            enc_i(1, 0, 0, 31),               # ADDI x31,x0,1
        ])
        send_sequence(dut_sock, sail_sock, reset_probe, "EndOfTrace-reset-probe")
        send_end_of_trace(dut_sock)
        print("PASS: EndOfTrace reset replayed PC, GPR, CSR, and 64 KiB memory state")

        dut_sock.shutdown(socket.SHUT_WR)
        sail_sock.shutdown(socket.SHUT_WR)
        return 0
    finally:
        if dut_sock is not None:
            dut_sock.close()
        if sail_sock is not None:
            sail_sock.close()
        for proc in (dut_proc, sail_proc):
            if proc.poll() is None:
                proc.terminate()
                try:
                    proc.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    proc.kill()
                    proc.wait()
        dut_log.close()
        sail_log.close()


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as exc:
        print(f"FAIL: direct RVFI-DII tandem test: {exc}", file=sys.stderr)
        sys.exit(1)
