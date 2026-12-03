#!/usr/bin/env python3
"""Independent RV32IM/Zicsr architectural oracle for tb_top's 45-event program.

This deliberately small interpreter is not a complete RISC-V model. It decodes
the instruction words in the captured trace, maintains its own integer register
file, byte-addressed memory and the two CSRs exercised by tb_top, then compares
architectural effects with the DUT trace. Unsupported instructions fail closed.
"""
import argparse
import csv
import copy
import sys
from pathlib import Path

MASK = 0xFFFFFFFF
EXPECTED_EVENTS = 45
# Golden words for the actually executed path in tb_top. Keeping this separate
# from the DUT trace prevents a corrupted instruction fetch from becoming its
# own reference input.
EXPECTED_INSTRUCTIONS = {
    0x00: 0x00a00093, 0x04: 0x00300113, 0x08: 0x002081b3,
    0x0c: 0x40208233, 0x10: 0x002092b3, 0x14: 0x00112333,
    0x18: 0x001133b3, 0x1c: 0x0020c433, 0x20: 0x0020d4b3,
    0x24: 0x0020e533, 0x28: 0x0020f5b3, 0x2c: 0xfff0c613,
    0x30: 0x0050e693, 0x34: 0x0070f713, 0x38: 0x4010d793,
    0x3c: 0x02208833, 0x40: 0x022098b3, 0x44: 0x0220a933,
    0x48: 0x0220b9b3, 0x4c: 0x0220ca33, 0x50: 0x0220dab3,
    0x54: 0x0220eb33, 0x58: 0x0220fbb3, 0x5c: 0x04000c13,
    0x60: 0x001c2023, 0x64: 0x000c2c83, 0x68: 0x002c00a3,
    0x6c: 0x001c4d03, 0x70: 0x002c1123, 0x74: 0x002c5d83,
    0x78: 0x00108463, 0x80: 0x00700e13, 0x84: 0x12345eb7,
    0x88: 0x00001f17, 0x8c: 0x00002c37, 0x90: 0x800c0c13,
    0x94: 0x300c1073, 0x98: 0x30002ff3, 0x9c: 0x34009073,
    0xa0: 0x34002173, 0xa4: 0x340131f3, 0xa8: 0x3402d273,
    0xac: 0x340162f3, 0xb0: 0x3400f373, 0xb4: 0x00000013,
}

def u32(x):
    return x & MASK

def sx(x, bits):
    sign = 1 << (bits - 1)
    return (x & (sign - 1)) - (x & sign)

def s32(x):
    return sx(x, 32)

def div_signed(a, b):
    if b == 0:
        return MASK
    if a == -0x80000000 and b == -1:
        return 0x80000000
    q = abs(a) // abs(b)
    return -q if (a < 0) ^ (b < 0) else q

def rem_signed(a, b):
    if b == 0:
        return u32(a)
    if a == -0x80000000 and b == -1:
        return 0
    q = div_signed(a, b)
    return u32(a - q * b)

class Oracle:
    def __init__(self):
        self.x = [0] * 32
        self.mem = {}                 # aligned 32-bit words, initially zero
        self.csr = {0x300: 0x1800, 0x340: 0, 0x341: 0, 0x342: 0, 0x343: 0}
        self.pc = 0

    def word(self, addr):
        return self.mem.get(addr & ~3, 0)

    def put_bytes(self, addr, value, count):
        for n in range(count):
            a = addr + n
            aligned = a & ~3
            old = self.word(aligned)
            shift = (a & 3) * 8
            self.mem[aligned] = u32((old & ~(0xff << shift)) |
                                    (((value >> (8*n)) & 0xff) << shift))

    def step(self, insn):
        pc = self.pc
        # The monitor samples architectural CSR state before the active edge.
        csr_snapshot = {address: self.csr.get(address, 0) for address in (0x300, 0x341, 0x342, 0x343)}
        op = insn & 0x7f
        rd = (insn >> 7) & 31
        f3 = (insn >> 12) & 7
        rs1 = (insn >> 15) & 31
        rs2 = (insn >> 20) & 31
        f7 = (insn >> 25) & 0x7f
        a, b = self.x[rs1], self.x[rs2]
        imm_i = sx(insn >> 20, 12)
        imm_s = sx(((insn >> 25) << 5) | ((insn >> 7) & 31), 12)
        imm_b = sx((((insn >> 31) & 1) << 12) |
                   (((insn >> 7) & 1) << 11) |
                   (((insn >> 25) & 0x3f) << 5) |
                   (((insn >> 8) & 0xf) << 1), 13)
        next_pc = u32(pc + 4)
        rd_value = 0
        reg_write = False
        ea = mem_addr = mem_rdata = mem_wdata = mem_wstrb = 0
        csr_addr = (insn >> 20) & 0xfff
        csr_old = self.csr.get(csr_addr, 0)
        csr_new = 0
        csr_write = False

        if op == 0x33:
            reg_write = True
            if f7 == 0x01:
                if f3 == 0: rd_value = a * b
                elif f3 == 1: rd_value = (s32(a) * s32(b)) >> 32
                elif f3 == 2: rd_value = (s32(a) * b) >> 32
                elif f3 == 3: rd_value = (a * b) >> 32
                elif f3 == 4: rd_value = div_signed(s32(a), s32(b))
                elif f3 == 5: rd_value = MASK if b == 0 else a // b
                elif f3 == 6: rd_value = rem_signed(s32(a), s32(b))
                elif f3 == 7: rd_value = a if b == 0 else a % b
                else: raise ValueError("invalid M funct3")
            elif f7 in (0, 0x20):
                sh = b & 31
                if f3 == 0: rd_value = a - b if f7 == 0x20 else a + b
                elif f3 == 1 and f7 == 0: rd_value = a << sh
                elif f3 == 2 and f7 == 0: rd_value = int(s32(a) < s32(b))
                elif f3 == 3 and f7 == 0: rd_value = int(a < b)
                elif f3 == 4 and f7 == 0: rd_value = a ^ b
                elif f3 == 5: rd_value = (s32(a) >> sh) if f7 == 0x20 else (a >> sh)
                elif f3 == 6 and f7 == 0: rd_value = a | b
                elif f3 == 7 and f7 == 0: rd_value = a & b
                else: raise ValueError("unsupported R-type encoding")
            else: raise ValueError("unsupported R-type funct7")
        elif op == 0x13:
            reg_write = True
            sh = (insn >> 20) & 31
            if f3 == 0: rd_value = a + imm_i
            elif f3 == 4: rd_value = a ^ u32(imm_i)
            elif f3 == 6: rd_value = a | u32(imm_i)
            elif f3 == 7: rd_value = a & u32(imm_i)
            elif f3 == 5 and ((insn >> 25) & 0x7f) == 0: rd_value = a >> sh
            elif f3 == 5 and ((insn >> 25) & 0x7f) == 0x20: rd_value = s32(a) >> sh
            elif f3 == 1 and ((insn >> 25) & 0x7f) == 0: rd_value = a << sh
            else: raise ValueError("unsupported I-type ALU encoding")
        elif op == 0x03:
            ea = u32(a + imm_i)
            mem_addr = ea & ~3
            mem_rdata = self.word(mem_addr)
            lane = (mem_rdata >> ((ea & 3) * 8)) & 0xff
            reg_write = True
            if f3 == 0: rd_value = sx(lane, 8)
            elif f3 == 4: rd_value = lane
            elif f3 == 1:
                if ea & 1: raise ValueError("misaligned LH in oracle program")
                half = (mem_rdata >> ((ea & 2) * 8)) & 0xffff
                rd_value = sx(half, 16)
            elif f3 == 5:
                if ea & 1: raise ValueError("misaligned LHU in oracle program")
                rd_value = (mem_rdata >> ((ea & 2) * 8)) & 0xffff
            elif f3 == 2:
                if ea & 3: raise ValueError("misaligned LW in oracle program")
                rd_value = mem_rdata
            else: raise ValueError("unsupported load funct3")
        elif op == 0x23:
            ea = u32(a + imm_s)
            mem_addr = ea & ~3
            mem_rdata = self.word(mem_addr)
            if f3 == 0:
                n = 1
                mem_wstrb = 1 << (ea & 3)
                mem_wdata = u32(b << ((ea & 3) * 8))
            elif f3 == 1:
                if ea & 1: raise ValueError("misaligned SH in oracle program")
                n = 2
                mem_wstrb = 0x3 << (ea & 2)
                mem_wdata = u32(b << ((ea & 2) * 8))
            elif f3 == 2:
                if ea & 3: raise ValueError("misaligned SW in oracle program")
                n = 4
                mem_wstrb = 0xf
                mem_wdata = b
            else: raise ValueError("unsupported store funct3")
            self.put_bytes(ea, b, n)
        elif op == 0x63:
            take = ((f3 == 0 and a == b) or
                    (f3 == 1 and a != b) or
                    (f3 == 4 and s32(a) < s32(b)) or
                    (f3 == 5 and s32(a) >= s32(b)) or
                    (f3 == 6 and a < b) or
                    (f3 == 7 and a >= b))
            if f3 not in (0, 1, 4, 5, 6, 7):
                raise ValueError("unsupported branch funct3")
            if take: next_pc = u32(pc + imm_b)
        elif op == 0x37:
            reg_write = True
            rd_value = insn & 0xfffff000
        elif op == 0x17:
            reg_write = True
            rd_value = u32(pc + (insn & 0xfffff000))
        elif op == 0x73 and f3 != 0:
            reg_write = True
            source = rs1 if f3 & 4 else a
            if (f3 & 3) == 1:
                csr_new, csr_write = source, True
            elif (f3 & 3) == 2:
                csr_new = csr_old | source
                csr_write = source != 0
            elif (f3 & 3) == 3:
                csr_new = csr_old & ~source
                csr_write = source != 0
            else: raise ValueError("unsupported CSR operation")
            rd_value = csr_old
            if csr_write:
                if csr_addr == 0x300:
                    self.csr[csr_addr] = (csr_new & 0x888) | 0x1800
                elif csr_addr == 0x340:
                    self.csr[csr_addr] = u32(csr_new)
                elif csr_addr == 0x341:
                    self.csr[csr_addr] = u32(csr_new) & 0xfffffffc
                elif csr_addr in (0x342, 0x343):
                    self.csr[csr_addr] = u32(csr_new)
                else:
                    raise ValueError("unsupported writable CSR in oracle program")
        else:
            raise ValueError(f"unsupported instruction 0x{insn:08x} at pc 0x{pc:08x}")

        rd_value = u32(rd_value)
        if reg_write and rd != 0:
            self.x[rd] = rd_value
        self.x[0] = 0
        result = {
            "pc": pc, "next_pc": next_pc, "rd": rd,
            "rd_write": int(reg_write and rd != 0), "rd_value": rd_value,
            "effective_address": ea, "memory_address": mem_addr,
            "memory_read_data": mem_rdata, "memory_write_data": mem_wdata,
            "memory_wstrb": mem_wstrb, "csr_write": int(csr_write),
            "csr_address": csr_addr, "csr_old": csr_old, "csr_new": u32(csr_new),
            "mstatus": csr_snapshot[0x300],
            "mepc": csr_snapshot[0x341], "mcause": csr_snapshot[0x342],
            "mtval": csr_snapshot[0x343],
            "trap_cause": 0, "trap_value": 0,
        }
        self.pc = next_pc
        return result

def parse_num(row, field):
    return int(row[field], 16) if field not in ("seq", "retired_count", "rd", "rd_write",
              "trap", "memory_wstrb", "csr_write", "csr_address") else int(row[field], 10 if field not in ("memory_wstrb","csr_address") else 16)

def check_rows(rows):
    if len(rows) != EXPECTED_EVENTS:
        raise AssertionError(f"expected {EXPECTED_EVENTS} trace events, got {len(rows)}")
    oracle = Oracle()
    for idx, row in enumerate(rows):
        if int(row["event_seq"]) != idx:
            raise AssertionError(f"event_seq discontinuity at row {idx}: {row['event_seq']}")
        if int(row["retired_count"]) != idx:
            raise AssertionError(f"retired_count mismatch at row {idx}")
        pc_word = int(row["pc"], 16)
        insn = int(row["insn"], 16)
        golden = EXPECTED_INSTRUCTIONS.get(pc_word)
        if golden is None or insn != golden:
            raise AssertionError(
                f"row {idx}: instruction fetch mismatch at pc=0x{pc_word:08x}: "
                f"DUT=0x{insn:08x}, expected={golden!r}")
        expected = oracle.step(insn)
        for field in ("pc", "next_pc", "rd", "rd_write", "rd_value",
                      "effective_address", "memory_address", "memory_read_data",
                      "memory_write_data", "memory_wstrb", "csr_write",
                      "csr_address", "csr_old", "csr_new", "mstatus", "mepc", "mcause", "mtval",
                      "trap_cause", "trap_value"):
            actual = parse_num(row, field)
            if actual != expected[field]:
                raise AssertionError(
                    f"row {idx} pc=0x{expected['pc']:08x} field {field}: "
                    f"DUT=0x{actual:x}, reference=0x{expected[field]:x}")
        if int(row["trap"]) != 0:
            raise AssertionError(f"unexpected trap in smoke trace at row {idx}")
    if oracle.pc != 0xb8:
        raise AssertionError(f"unexpected final PC 0x{oracle.pc:08x}")
    return len(rows)

def self_test(rows):
    # Negative controls prove the checker rejects independent architectural faults.
    for field, bad, index in (("insn", "ffffffff", 0),
                              ("rd_value", "deadbeef", 2),
                              ("next_pc", "00000000", 2),
                              ("memory_wstrb", "0", 24)):
        mutant = copy.deepcopy(rows)
        mutant[index][field] = bad
        try:
            check_rows(mutant)
        except AssertionError:
            continue
        raise AssertionError(f"negative control failed: mutation of {field} was not detected")

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("trace", type=Path)
    args = parser.parse_args()
    with args.trace.open(newline="") as f:
        rows = list(csv.DictReader(f))
    count = check_rows(rows)
    self_test(rows)
    print(f"PASS: independent architectural oracle matched {count} retirement events")
    print("PASS: negative controls detected corrupted instruction fetch, rd_value, next_pc, and memory_wstrb")

if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"FAIL: retirement reference check: {exc}", file=sys.stderr)
        sys.exit(1)
