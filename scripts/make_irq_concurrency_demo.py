#!/usr/bin/env python3
"""Generate a deterministic RV32I image for simultaneous IRQ-source service.

This small encoder is specific to this regression; it is not a general
RISC-V assembler. Global MIE stays clear until I2C DONE, UART RX and external
IRQ levels are simultaneously pending.
"""
from __future__ import annotations

from pathlib import Path

MASK32 = 0xFFFF_FFFF
RESET_PC = 0x8000_0000
ISR_INDEX = 128
NOP = 0x00000013

program: list[int] = []
labels: dict[str, int] = {}
branches: list[tuple[int, int, str]] = []


def emit(word: int) -> int:
    program.append(word & MASK32)
    return len(program) - 1


def mark(name: str) -> None:
    if name in labels:
        raise ValueError(f"duplicate label: {name}")
    labels[name] = len(program)


def lui(rd: int, imm20: int) -> int:
    return (((imm20 & 0xFFFFF) << 12) | (rd << 7) | 0x37) & MASK32


def addi(rd: int, rs1: int, imm: int) -> int:
    if not -2048 <= imm <= 2047:
        raise ValueError(f"ADDI immediate out of range: {imm}")
    return (((imm & 0xFFF) << 20) | (rs1 << 15) | (rd << 7) | 0x13) & MASK32


def lw(rd: int, rs1: int, imm: int) -> int:
    if not -2048 <= imm <= 2047:
        raise ValueError(f"LW immediate out of range: {imm}")
    return (((imm & 0xFFF) << 20) | (rs1 << 15) | (2 << 12) | (rd << 7) | 0x03) & MASK32


def sw(rs2: int, rs1: int, imm: int) -> int:
    if not -2048 <= imm <= 2047:
        raise ValueError(f"SW immediate out of range: {imm}")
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
    if not -2048 <= imm <= 2047:
        raise ValueError(f"ANDI immediate out of range: {imm}")
    return (((imm & 0xFFF) << 20) | (rs1 << 15) | (7 << 12) | (rd << 7) | 0x13) & MASK32


def beq(rs1: int, rs2: int, offset: int) -> int:
    if offset % 2 or not -4096 <= offset <= 4094:
        raise ValueError(f"BEQ offset out of range/alignment: {offset}")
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


def branch_eq_zero(rs: int, target: str) -> None:
    index = emit(0)
    branches.append((index, rs, target))


def poll_i2c(label: str) -> None:
    mark(label)
    emit(lw(3, 1, 4))
    emit(andi(4, 3, 2))
    branch_eq_zero(4, label)


def build_program() -> list[int]:
    program.clear()
    labels.clear()
    branches.clear()

    emit(lui(1, 0x40000))             # I2C base
    emit(lui(6, 0x80000))
    emit(addi(6, 6, 0x200))           # ISR at 0x80000200
    emit(csrrw(0, 0x305, 6))          # mtvec
    emit(lui(7, 1))
    emit(addi(7, 7, -2048))           # MEIE=0x800
    emit(csrrw(0, 0x304, 7))          # mie.MEIE; global MIE remains 0

    emit(addi(2, 0, 1))
    emit(sw(2, 1, 0x00))              # I2C enable
    emit(addi(2, 0, 24))
    emit(sw(2, 1, 0x10))              # CLKDIV at 50 MHz / 1 MHz I2C
    emit(addi(2, 0, 0x50))
    emit(sw(2, 1, 0x14))              # TARGET=0x50
    emit(addi(2, 0, 1))
    emit(sw(2, 1, 0x1C))              # IRQ_EN.DONE

    emit(addi(2, 0, 1))
    emit(sw(2, 1, 0x18))              # START
    poll_i2c("poll_start_done")
    emit(addi(2, 0, 5))
    emit(sw(2, 1, 0x18))              # address + W
    poll_i2c("poll_address_write_done")
    emit(addi(2, 0, 2))
    emit(sw(2, 1, 0x08))              # sensor register pointer
    emit(addi(2, 0, 3))
    emit(sw(2, 1, 0x18))              # write pointer
    poll_i2c("poll_pointer_done")
    emit(addi(2, 0, 1))
    emit(sw(2, 1, 0x18))              # repeated START
    poll_i2c("poll_restart_done")
    emit(addi(2, 0, 6))
    emit(sw(2, 1, 0x18))              # address + R
    poll_i2c("poll_address_read_done")
    emit(addi(2, 0, 4))
    emit(sw(2, 1, 0x18))              # read one byte, final NACK
    poll_i2c("poll_read_done")
    emit(lw(5, 1, 0x0C))              # x5=0x5A
    emit(addi(2, 0, 2))
    emit(sw(2, 1, 0x18))              # STOP
    poll_i2c("poll_stop_done")

    emit(lui(9, 0x40000))
    emit(addi(9, 9, 0x100))           # UART base 0x40000100
    emit(addi(2, 0, 16))
    emit(sw(2, 9, 0x08))              # BAUD_DIV=16
    emit(addi(2, 0, 2))
    emit(sw(2, 9, 0x0C))              # RX only
    emit(addi(2, 0, 1))
    emit(sw(2, 9, 0x10))              # IRQ_EN.RX
    mark("poll_uart_rx")
    emit(lw(11, 9, 0x04))             # UART STATUS
    emit(andi(11, 11, 4))             # RX_VALID
    branch_eq_zero(11, "poll_uart_rx")
    emit(addi(8, 0, 8))
    emit(csrrw(0, 0x300, 8))          # enable global MIE after pending
    mark("main_wait")
    emit(0x0000006F)

    if len(program) > ISR_INDEX:
        raise ValueError(f"main program overlaps ISR: {len(program)} words")
    while len(program) < ISR_INDEX:
        emit(NOP)

    emit(addi(2, 0, 2))
    emit(sw(2, 1, 0x20))              # I2C IRQ_STATUS W1C DONE
    emit(lw(14, 9, 0x04))             # UART STATUS snapshot
    emit(lw(13, 9, 0x00))             # UART DATA read-to-clear
    emit(lui(12, 0x80000))            # RAM base
    emit(sw(13, 12, 0x00))            # RAM[0] = RX byte
    emit(sw(14, 12, 0x04))            # RAM[1] = pre-clear UART STATUS
    for _ in range(6):
        emit(NOP)
    emit(0x30200073)                  # MRET

    if len(program) > 256:
        raise ValueError("firmware exceeds 256-word ROM")
    while len(program) < 256:
        emit(NOP)

    for index, rs1, target in branches:
        if target not in labels:
            raise ValueError(f"unknown branch target: {target}")
        program[index] = beq(rs1, 0, (labels[target] - index) * 4)

    main_wait_pc = RESET_PC + labels["main_wait"] * 4
    if main_wait_pc != 0x80000108:
        raise AssertionError(f"unexpected interrupted PC: 0x{main_wait_pc:08X}")
    if len(program) != 256:
        raise AssertionError(f"ROM image must contain 256 words, got {len(program)}")
    return program


def main() -> None:
    words = build_program()
    output = Path(__file__).resolve().parents[1] / "firmware" / "irq_concurrency_demo.hex"
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text("".join(f"{word:08X}\n" for word in words), encoding="ascii")
    print(f"Wrote {len(words)} words; mtvec=0x{RESET_PC + ISR_INDEX*4:08X}; mepc=0x80000108")


if __name__ == "__main__":
    main()
