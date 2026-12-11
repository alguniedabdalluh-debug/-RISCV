#!/usr/bin/env python3
"""Generate the deterministic RV32I program used by the CPU-UART MMIO test.

This is a deliberately small instruction encoder for one regression program;
it is not a general-purpose RISC-V assembler.
"""
from __future__ import annotations

from pathlib import Path

MASK32 = 0xFFFF_FFFF


def lui(rd: int, imm20: int) -> int:
    return (((imm20 & 0xFFFFF) << 12) | (rd << 7) | 0x37) & MASK32


def addi(rd: int, rs1: int, imm: int) -> int:
    assert -2048 <= imm <= 2047
    return (((imm & 0xFFF) << 20) | (rs1 << 15) | (rd << 7) | 0x13) & MASK32


def lw(rd: int, rs1: int, imm: int) -> int:
    assert -2048 <= imm <= 2047
    return (((imm & 0xFFF) << 20) | (rs1 << 15) | (2 << 12) | (rd << 7) | 0x03) & MASK32


def sw(rs2: int, rs1: int, imm: int) -> int:
    assert -2048 <= imm <= 2047
    value = imm & 0xFFF
    return (
        ((value >> 5) << 25)
        | (rs2 << 20)
        | (rs1 << 15)
        | (2 << 12)
        | ((value & 0x1F) << 7)
        | 0x23
    ) & MASK32


def andi(rd: int, rs1: int, imm: int) -> int:
    assert -2048 <= imm <= 2047
    return (((imm & 0xFFF) << 20) | (rs1 << 15) | (7 << 12) | (rd << 7) | 0x13) & MASK32


def branch(rs1: int, rs2: int, offset: int, funct3: int) -> int:
    assert offset % 2 == 0 and -4096 <= offset <= 4094
    value = offset & 0x1FFF
    return (
        (((value >> 12) & 1) << 31)
        | (((value >> 5) & 0x3F) << 25)
        | (rs2 << 20)
        | (rs1 << 15)
        | (funct3 << 12)
        | (((value >> 1) & 0xF) << 8)
        | (((value >> 11) & 1) << 7)
        | 0x63
    ) & MASK32


def jal(rd: int, offset: int) -> int:
    assert offset % 2 == 0 and -1_048_576 <= offset <= 1_048_574
    value = offset & 0x1F_FFFF
    return (
        (((value >> 20) & 1) << 31)
        | (((value >> 1) & 0x3FF) << 21)
        | (((value >> 11) & 1) << 20)
        | (((value >> 12) & 0xFF) << 12)
        | (rd << 7)
        | 0x6F
    ) & MASK32


def decode_branch_offset(word: int) -> int:
    value = (
        (((word >> 31) & 1) << 12)
        | (((word >> 7) & 1) << 11)
        | (((word >> 25) & 0x3F) << 5)
        | (((word >> 8) & 0xF) << 1)
    )
    return value - 0x2000 if value & 0x1000 else value


def build_program() -> list[int]:
    # UART_BASE = 0x40000100. Configure a short, deterministic 16-cycle bit
    # period and enable both directions. Interrupts remain disabled here:
    # this regression isolates the CPU polling path; ISR coverage is separate.
    words = [
        lui(1, 0x40000),          # x1 = 0x40000000
        addi(1, 1, 0x100),        # x1 = UART_BASE
        addi(2, 0, 16),           # x2 = 16 clocks/bit
        sw(2, 1, 0x08),           # BAUD_DIV = 16
        addi(2, 0, 3),            # TX_EN | RX_EN
        sw(2, 1, 0x0C),           # CTRL = 3
        addi(3, 0, 0xA5),         # TX payload
        sw(3, 1, 0x00),           # DATA = 0xA5
        lw(4, 1, 0x04),           # poll STATUS.TX_DONE
        andi(5, 4, 0x20),
        branch(5, 0, -8, 0),      # loop while TX_DONE == 0
        lw(4, 1, 0x04),           # poll STATUS.RX_VALID
        andi(5, 4, 0x04),
        branch(5, 0, -8, 0),      # loop while RX_VALID == 0
        lw(6, 1, 0x00),           # DATA read consumes RX_VALID
        andi(7, 6, 0xFF),         # retain received byte
        addi(8, 0, 0x3C),         # expected host byte
        lui(9, 0x80000),          # RAM_BASE
        branch(7, 8, 20, 1),      # BNE -> failure marker if byte mismatches
        sw(7, 9, 0x00),           # RAM[0] = received byte
        addi(10, 0, 1),
        sw(10, 9, 0x04),          # RAM[1] = PASS marker
        jal(0, 0),                # success park
        addi(10, 0, 2),           # failure path
        sw(10, 9, 0x04),          # RAM[1] = FAIL marker
        jal(0, 0),                # failure park
    ]

    expected_targets = {10: 8, 13: 11, 18: 23}
    for index, target in expected_targets.items():
        if index * 4 + decode_branch_offset(words[index]) != target * 4:
            raise AssertionError(
                f"branch at instruction {index} does not target instruction {target}"
            )
    if len(words) != 26:
        raise AssertionError(f"Unexpected firmware size: {len(words)} words")
    return words


def main() -> None:
    words = build_program()
    output = Path(__file__).resolve().parents[1] / "firmware" / "uart_mmio_demo.hex"
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text("".join(f"{word:08X}\n" for word in words), encoding="ascii")
    print(f"Wrote {len(words)} instructions to {output}")


if __name__ == "__main__":
    main()
