/*
 * Freestanding RV32IM C acceptance firmware for CPU-driven I2C sensor access.
 * The CPU performs the entire transaction through its production MMIO port.
 */
typedef unsigned int u32;
typedef unsigned char u8;
#define I2C_BASE 0x40000000u
#define I2C_CTRL (*(volatile u32 *)(I2C_BASE + 0x00u))
#define I2C_STATUS (*(volatile u32 *)(I2C_BASE + 0x04u))
#define I2C_TXDATA (*(volatile u32 *)(I2C_BASE + 0x08u))
#define I2C_RXDATA (*(volatile u32 *)(I2C_BASE + 0x0Cu))
#define I2C_CLKDIV (*(volatile u32 *)(I2C_BASE + 0x10u))
#define I2C_TARGET (*(volatile u32 *)(I2C_BASE + 0x14u))
#define I2C_CMD (*(volatile u32 *)(I2C_BASE + 0x18u))
#define I2C_IRQ_EN (*(volatile u32 *)(I2C_BASE + 0x1Cu))
#define I2C_IRQ_STATUS (*(volatile u32 *)(I2C_BASE + 0x20u))
#define UART_BASE 0x40000100u
#define UART_DATA (*(volatile u32 *)(UART_BASE + 0x00u))
#define UART_STATUS (*(volatile u32 *)(UART_BASE + 0x04u))
#define UART_BAUD_DIV (*(volatile u32 *)(UART_BASE + 0x08u))
#define UART_CTRL (*(volatile u32 *)(UART_BASE + 0x0Cu))
#define RESULT_BASE ((volatile u32 *)0x90000040u)
#define SCRATCH_BASE ((volatile u32 *)0x90000060u)
#define PASS_MAGIC 0xC0DEC0DEu
#define FAIL_MAGIC 0xBAD0BAD0u
#define I2C_DONE (1u << 1)
#define I2C_ERROR_MASK ((1u << 2) | (1u << 3) | (1u << 4))
#define I2C_BUSY_OR_ACTIVE ((1u << 0) | (1u << 5))
#define I2C_POLL_LIMIT 500000u
#define ISR_ADDRESS 0x800007C0u

__attribute__((noinline)) static u32 multiply_probe(u32 lhs, u32 rhs) { return lhs * rhs; }
__attribute__((noinline)) static u32 divide_probe(u32 lhs, u32 rhs) { return lhs / rhs; }
__attribute__((noinline)) static u32 remainder_probe(u32 lhs, u32 rhs) { return lhs % rhs; }

static const char banner[] = "RV32 I2C PASS\r\n";

static u32 wait_i2c_done(void)
{
    u32 spin;
    for (spin = 0u; spin < I2C_POLL_LIMIT; ++spin) {
        const u32 status = I2C_STATUS;
        if ((status & I2C_DONE) != 0u)
            return ((status & I2C_ERROR_MASK) == 0u) ? 1u : 0u;
    }
    return 0u;
}
static u32 issue_i2c_command(u32 command)
{
    I2C_CMD = command;
    return wait_i2c_done();
}
static void uart_putc(u8 value)
{
    while ((UART_STATUS & 0x01u) != 0u) { }
    UART_DATA = (u32)value;
    while ((UART_STATUS & 0x01u) != 0u) { }
}
static void publish_failure(u32 code)
{
    volatile u32 *const result = RESULT_BASE;
    result[1] = code;
    result[0] = FAIL_MAGIC;
    for (;;) __asm__ volatile ("nop");
}

int main(void)
{
    volatile u32 *const result = RESULT_BASE;
    volatile u32 *const scratch = SCRATCH_BASE;
    const u32 mtvec = ISR_ADDRESS;
    const u32 input_a = 0x12345678u;
    const u32 input_b = 0x00000123u;
    u32 sensor_value, i2c_status, i2c_irq_status;
    u32 product, quotient, remainder, ok, spin, index;

    __asm__ volatile ("csrw mtvec, %0" :: "r"(mtvec) : "memory");
    __asm__ volatile ("csrw mie, %0" :: "r"(0x800u) : "memory");
    __asm__ volatile ("csrw mstatus, %0" :: "r"(0x8u) : "memory");

    scratch[0] = input_a;
    scratch[1] = input_b;
    if (scratch[0] != input_a || scratch[1] != input_b) publish_failure(1u);
    product = multiply_probe(scratch[0], scratch[1]);
    quotient = divide_probe(scratch[0], scratch[1]);
    remainder = remainder_probe(scratch[0], scratch[1]);
    if (product != 0xB17E4A68u || quotient != 0x001003D0u || remainder != 0x00000108u)
        publish_failure(2u);

    I2C_IRQ_EN = 0u;
    I2C_CTRL = 1u;
    I2C_CLKDIV = 249u;
    I2C_TARGET = 0x50u;
    if (!issue_i2c_command(1u)) publish_failure(3u); /* START */
    if (!issue_i2c_command(5u)) publish_failure(4u); /* ADDRESS + W */
    I2C_TXDATA = 0x02u;
    if (!issue_i2c_command(3u)) publish_failure(5u); /* WRITE pointer */
    if (!issue_i2c_command(1u)) publish_failure(6u); /* repeated START */
    if (!issue_i2c_command(6u)) publish_failure(7u); /* ADDRESS + R */
    if (!issue_i2c_command(4u)) publish_failure(8u); /* READ, final NACK */

    sensor_value = I2C_RXDATA & 0xFFu;
    scratch[2] = sensor_value;
    if (!issue_i2c_command(2u)) publish_failure(9u); /* STOP */
    if (sensor_value != 0x5Au || scratch[2] != 0x5Au) publish_failure(10u);

    /* DONE is sticky after STOP. Enabling its source creates one MEIP level. */
    I2C_IRQ_EN = 1u;
    for (spin = 0u; spin < I2C_POLL_LIMIT; ++spin) {
        if ((I2C_IRQ_STATUS & 1u) == 0u) break;
    }
    if ((I2C_IRQ_STATUS & 1u) != 0u) publish_failure(11u);

    i2c_status = I2C_STATUS;
    i2c_irq_status = I2C_IRQ_STATUS;
    ok = (sensor_value == 0x5Au) &&
         ((i2c_status & (I2C_ERROR_MASK | I2C_BUSY_OR_ACTIVE)) == 0u) &&
         ((i2c_irq_status & 0x1Fu) == 0u);

    UART_BAUD_DIV = 16u;
    UART_CTRL = 1u;
    for (index = 0u; banner[index] != '\0'; ++index) uart_putc((u8)banner[index]);

    result[1] = sensor_value;
    result[2] = product;
    result[3] = quotient;
    result[4] = remainder;
    result[5] = i2c_status;
    result[6] = i2c_irq_status;
    result[7] = UART_STATUS;
    result[0] = ok ? PASS_MAGIC : FAIL_MAGIC;
    for (;;) __asm__ volatile ("nop");
}
