#!/usr/bin/env python3
"""Independent deterministic radix-4 Booth arithmetic cross-check."""
MASK32 = (1 << 32) - 1
MASK64 = (1 << 64) - 1


def as_signed(value: int, signed: bool) -> int:
    value &= MASK32
    return value - (1 << 32) if signed and (value & (1 << 31)) else value


def booth_reference(a: int, b: int, signed_a: bool, signed_b: bool) -> int:
    """17-group radix-4 modified Booth model, returning product modulo 2**64."""
    multiplicand = as_signed(a, signed_a)
    multiplier = as_signed(b, signed_b)
    encoded = multiplier & ((1 << 34) - 1)
    total = 0

    for group in range(17):
        if group == 0:
            code = (((encoded >> 1) & 1) << 2) | ((encoded & 1) << 1)
        else:
            code = (
                (((encoded >> (2 * group + 1)) & 1) << 2)
                | (((encoded >> (2 * group)) & 1) << 1)
                | ((encoded >> (2 * group - 1)) & 1)
            )

        digit = {
            0b000: 0,
            0b001: 1,
            0b010: 1,
            0b011: 2,
            0b100: -2,
            0b101: -1,
            0b110: -1,
            0b111: 0,
        }[code]
        total += (digit * multiplicand) << (2 * group)

    return total & MASK64


def golden_product(a: int, b: int, signed_a: bool, signed_b: bool) -> int:
    return (as_signed(a, signed_a) * as_signed(b, signed_b)) & MASK64


def xorshift32(state: int) -> int:
    state ^= (state << 13) & MASK32
    state ^= state >> 17
    state ^= (state << 5) & MASK32
    return state & MASK32


def main() -> None:
    directed = [
        0x00000000, 0x00000001, 0x00000002, 0x00000003,
        0x00000007, 0x0000000F, 0x00000010, 0x0000001F,
        0x7FFFFFFF, 0x80000000, 0x80000001, 0xFFFFFFFF,
        0xFFFFFFFE, 0x55555555, 0xAAAAAAAA, 0xDEADBEEF,
    ]
    vectors = [(a, b) for a in directed for b in directed]
    rng_state = 0xC001D00D
    for _ in range(100_000):
        rng_state = xorshift32(rng_state)
        a = rng_state
        rng_state = xorshift32(rng_state)
        b = rng_state
        vectors.append((a, b)))

    checks = 0
    for a, b in vectors:
        for signed_a in (False, True):
            for signed_b in (False, True):
                got = booth_reference(a, b, signed_a, signed_b)
                expected = golden_product(a, b, signed_a, signed_b)
                if got != expected:
                    raise AssertionError(
                        f"Mismatch sa={signed_a} sb={signed_b} "
                        f"a=0x{a:08x} b=0x{b:08x} "
                        f"got=0x{got:016x} expected=0x{expected:016x}"
                    )
                checks += 1

    print(
        f"PASS: Python Booth model {checks:,} comparisons "
        f"({len(vectors):,} operand pairs × 4 signedness modes)"
    )


if __name__ == "__main__":
    main()
