/*
 * Freestanding RV32IM C acceptance firmware for the existing MMIO demo top.
 * No libc, startup runtime, hosted OS, or simulator-specific system calls.
 */
typedef unsigned int u32;
typedef unsigned char u8;

#define UART_BASE       0x40000100u
#define UART_DATA       (*(volatile u32 *)(UART_BASE + 0x00u))
#define UART_STATUS     (*(volatile u32 *)(UART_BASE + 0x04u))
#define UART_BAUD_DIV   (*(volatile u32 *)(UART_BASE + 0x08u))
#define UART_CTRL       (*(volatile u32 *)(UART_BASE + 0x0Cu))

#define RESULT_BASE     ((volatile u32 *)0x90000040u)
#define SCRATCH_BASE    ((volatile u32 *)0x90000060u)
#define PASS_MAGIC      0xC0DEC0DEu
#define FAIL_MAGIC      0xBAD0BAD0u

/* These noinline routines make the M-extension operations visible in ELF disassembly. */
__attribute__((noinline)) static u32 multiply_probe(u32 lhs, u32 rhs)
{
    return lhs * rhs;
}

__attribute__((noinline)) static u32 divide_probe(u32 lhs, u32 rhs)
{
    return lhs / rhs;
}

__attribute__((noinline)) static u32 remainder_probe(u32 lhs, u32 rhs)
{
    return lhs % rhs;
}

static const char banner[] = "RV32 C PASS\r\n";

static void uart_putc(u8 value)
{
    while ((UART_STATUS & 0x01u) != 0u) {
        /* Wait until the 8N1 transmitter is idle. */
    }
    UART_DATA = (u32)value;
    while ((UART_STATUS & 0x01u) != 0u) {
        /* Wait for the complete frame, including the stop bit. */
    }
}

int main(void)
{
    volatile u32 *const result = RESULT_BASE;
    volatile u32 *const scratch = SCRATCH_BASE;
    const u32 input_a = 0x12345678u;
    const u32 input_b = 0x00000123u;
    u32 a;
    u32 b;
    u32 product;
    u32 quotient;
    u32 remainder;
    u32 index;
    u32 ok;

    /* Exercise data-memory stores and loads before using their values. */
    scratch[0] = input_a;
    scratch[1] = input_b;
    a = scratch[0];
    b = scratch[1];

    product = multiply_probe(a, b);
    quotient = divide_probe(a, b);
    remainder = remainder_probe(a, b);

    ok = (a == input_a) && (b == input_b) &&
         (product == 0xB17E4A68u) &&
         (quotient == 0x001003D0u) &&
         (remainder == 0x00000108u);

    /* Configure the transmitter with a simulation-friendly 16-clock bit period. */
    UART_BAUD_DIV = 16u;
    UART_CTRL = 1u; /* TX enable; RX is not needed for this first C acceptance test. */

    for (index = 0u; banner[index] != '\0'; ++index) {
        uart_putc((u8)banner[index]);
    }

    /* Publish all observations after the serial transfer is complete. */
    result[1] = product;
    result[2] = quotient;
    result[3] = remainder;
    result[4] = UART_STATUS;
    result[0] = ok ? PASS_MAGIC : FAIL_MAGIC;

    for (;;) {
        __asm__ volatile ("nop");
    }
}
