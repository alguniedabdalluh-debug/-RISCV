#!/usr/bin/env python3
"""Generate the deterministic RV32I firmware image used by the I2C MMIO system test.

This is a tiny, explicit encoder for the small instruction subset used by this
single demo. It is not a general RISC-V assembler.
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


def beq(rs1: int, rs2: int, offset: int) -> int:
    assert offset % 2 == 0 and -4096 <= offset <= 4094
    value = offset & 0x1FFF
    return (
        (((value >> 12) & 1) << 31)
        | (((value >> 5) & 0x3F) << 25)
        | (rs2 << 20)
        | (rs1 << 15)
        | (((value >> 1) & 0xF) << 8)
        | (((value >> 11) & 1) << 7)
        | 0x63
    ) & MASK32


def csrrw(rd: int, csr: int, rs1: int) -> int:
    return ((csr << 20) | (rs1 << 15) | (1 << 12) | (rd << 7) | 0x73) & MASK32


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


program: list[tuple[int, str]] = []


def emit(word: int, label: str) -> None:
    program.append((word & MASK32, label))


def poll_done() -> None:
    # lw x3, STATUS(x1); andi x4,x3,DONE; beq x4,x0, previous LW.
    emit(lw(3, 1, 4), "poll STATUS")
    emit(andi(4, 3, 2), "mask STATUS.DONE")
    emit(beq(4, 0, -8), "loop while not DONE")


def build_program() -> list[tuple[int, str]]:
    global program
    program = []

    emit(lui(1, 0x40000), "MMIO base 0x40000000")
    # Configure Machine interrupt vector and enable MEIP/global MIE.
    emit(lui(6, 0x80000), "ISR base high")
    emit(addi(6, 6, 0xF0), "ISR address 0x800000F0")
    emit(csrrw(0, 0x305, 6), "CSRRW mtvec,x6")
    emit(lui(7, 1), "mie temporary high")
    emit(addi(7, 7, -2048), "mie.MEIE = 0x800")
    emit(csrrw(0, 0x304, 7), "CSRRW mie,x7")
    emit(addi(8, 0, 8), "mstatus.MIE = 1")
    emit(csrrw(0, 0x300, 8), "CSRRW mstatus,x8")

    # Keep IRQ_EN disabled while polling command completion.
    emit(addi(2, 0, 1), "CTRL enable")
    emit(sw(2, 1, 0), "SW CTRL")
    emit(addi(2, 0, 249), "CLKDIV=249, nominal 100 kHz at 50 MHz")
    emit(sw(2, 1, 0x10), "SW CLKDIV")
    emit(addi(2, 0, 0x50), "TARGET=0x50")
    emit(sw(2, 1, 0x14), "SW TARGET")

    emit(addi(2, 0, 1), "CMD START")
    emit(sw(2, 1, 0x18), "SW CMD START")
    poll_done()

    emit(addi(2, 0, 5), "CMD ADDRESS WRITE")
    emit(sw(2, 1, 0x18), "SW CMD ADDRESS W")
    poll_done()

    emit(addi(2, 0, 2), "TXDATA register pointer 0x02")
    emit(sw(2, 1, 0x08), "SW TXDATA pointer")
    emit(addi(2, 0, 3), "CMD WRITE")
    emit(sw(2, 1, 0x18), "SW CMD pointer")
    poll_done()

    emit(addi(2, 0, 1), "CMD repeated START")
    emit(sw(2, 1, 0x18), "SW repeated START")
    poll_done()

    emit(addi(2, 0, 6), "CMD ADDRESS READ")
    emit(sw(2, 1, 0x18), "SW CMD ADDRESS R")
    poll_done()

    emit(addi(2, 0, 4), "CMD READ with final NACK")
    emit(sw(2, 1, 0x18), "SW CMD READ")
    poll_done()
    emit(lw(5, 1, 0x0C), "Load RXDATA into x5")

    emit(addi(2, 0, 2), "CMD STOP")
    emit(sw(2, 1, 0x18), "SW CMD STOP")
    poll_done()

    # DONE remains sticky; enabling IRQ now creates a single level interrupt.
    emit(addi(2, 0, 1), "IRQ_EN.DONE = 1")
    emit(sw(2, 1, 0x1C), "SW IRQ_EN")
    emit(jal(0, 0), "main wait loop")

    # The vector is at instruction index 60 = 0x800000F0.
    if len(program) > 60:
        raise ValueError(f"main firmware overflowed ISR slot: {len(program)} instructions")
    while len(program) < 60:
        emit(0x00000013, "alignment NOP")

    emit(addi(2, 0, 2), "ISR: clear STATUS.DONE")
    emit(sw(2, 1, 0x20), "ISR: W1C IRQ_STATUS")
    emit(0x00000013, "ISR CDC deassert wait 1")
    emit(0x00000013, "ISR CDC deassert wait 2")
    emit(0x00000013, "ISR CDC deassert wait 3")
    emit(0x30200073, "MRET")

    if len(program) > 128:
        raise ValueError("Firmware exceeds the configured instruction ROM")
    return program


def main() -> None:
    words = build_program()
    output = Path(__file__).resolve().parents[1] / "firmware" / "i2c_mmio_demo.hex"
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text("".join(f"{word:08X}\n" for word, _ in words), encoding="ascii")

    # Guard the polling branch and fixed ISR address.
    for index, (word, label) in enumerate(words):
        if label == "loop while not DONE":
            value = (
                (((word >> 31) & 1) << 12)
                | (((word >> 7) & 1) << 11)
                | (((word >> 25) & 0x3F) << 5)
                | (((word >> 8) & 0xF) << 1)
            )
            if value & 0x1000:
                value -= 0x2000
            if index * 4 + value != (index - 2) * 4:
                raise AssertionError("polling branch target is not the STATUS load")
    if words[60][0] != addi(2, 0, 2):
        raise AssertionError("ISR entry is not located at 0x800000F0")

    print(f"Wrote {len(words)} instructions to {output}")


if __name__ == "__main__":
    main()
