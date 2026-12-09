/* Freestanding RV32IM C test for Machine-mode UART RX/TX/error interrupts. */
typedef unsigned int u32;
typedef unsigned char u8;
#define UART_BASE 0x40000100u
#define UART_DATA (*(volatile u32 *)(UART_BASE+0x00u))
#define UART_STATUS (*(volatile u32 *)(UART_BASE+0x04u))
#define UART_BAUD_DIV (*(volatile u32 *)(UART_BASE+0x08u))
#define UART_CTRL (*(volatile u32 *)(UART_BASE+0x0Cu))
#define UART_IRQ_EN (*(volatile u32 *)(UART_BASE+0x10u))
#define UART_IRQ_STATUS (*(volatile u32 *)(UART_BASE+0x14u))
#define RESULT_BASE ((volatile u32 *)0x90000040u)
#define PASS_MAGIC 0xC0DEC0DEu
#define FAIL_MAGIC 0xBAD0BAD0u
#define TRAP_ENTRY 0x80000800u
#define POLL_LIMIT 500000u
#define ST_RX_VALID (1u<<2)
#define ST_RX_OVERRUN (1u<<3)
#define ST_TX_DONE (1u<<5)
#define IRQ_RX_VALID (1u<<0)
#define IRQ_TX_DONE (1u<<1)
#define IRQ_RX_OVERRUN (1u<<2)
#define IRQ_FRAME_ERR (1u<<3)
#define IRQ_CONFIG_ERR (1u<<4)
#define IRQ_TX_OVERRUN (1u<<5)
#define IRQ_STICKY_MASK 0x3Eu

volatile u32 isr_count,rx_count,tx_done_count,frame_error_count;
volatile u32 rx_overrun_count,config_error_count,tx_overrun_count;
volatile u32 spurious_irq_count,last_irq_snapshot,last_rx_byte,combined_rx_overrun_count;

static void publish_failure(u32 code) {
    volatile u32 *r=RESULT_BASE; r[1]=code; r[0]=FAIL_MAGIC;
    for (;;) __asm__ volatile("nop");
}
void uart_irq_service(void) {
    const u32 pending=UART_IRQ_STATUS;
    const u32 clear_mask=pending&IRQ_STICKY_MASK;
    last_irq_snapshot=pending;
    if (pending&IRQ_RX_VALID) { last_rx_byte=UART_DATA&0xFFu; ++rx_count; }
    if (pending&IRQ_TX_DONE) ++tx_done_count;
    if (pending&IRQ_RX_OVERRUN) ++rx_overrun_count;
    if (pending&IRQ_FRAME_ERR) ++frame_error_count;
    if (pending&IRQ_CONFIG_ERR) ++config_error_count;
    if (pending&IRQ_TX_OVERRUN) ++tx_overrun_count;
    if ((pending&(IRQ_RX_VALID|IRQ_RX_OVERRUN))==(IRQ_RX_VALID|IRQ_RX_OVERRUN))
        ++combined_rx_overrun_count;
    if (clear_mask) UART_IRQ_STATUS=clear_mask;
    if ((pending&(IRQ_RX_VALID|IRQ_STICKY_MASK))==0u) ++spurious_irq_count;
    ++isr_count;
}
static void wait_counter(volatile u32 *counter,u32 expected,u32 fail_code) {
    u32 spin; for (spin=0;spin<POLL_LIMIT;++spin) if (*counter>=expected) return;
    publish_failure(fail_code);
}
static void uart_putc(u8 c) {
    while (UART_STATUS&1u) { } UART_DATA=c; while (UART_STATUS&1u) { }
}
static const char banner[]="UART IRQ PASS\\r\\n";
__attribute__((noinline)) static u32 multiply_probe(u32 a,u32 b) { return a*b; }
__attribute__((noinline)) static u32 divide_probe(u32 a,u32 b) { return a/b; }
__attribute__((noinline)) static u32 remainder_probe(u32 a,u32 b) { return a%b; }

int main(void) {
    volatile u32 *r=RESULT_BASE;
    const u32 vector=TRAP_ENTRY;
    volatile u32 arithmetic_a=0x12345678u,arithmetic_b=0x00000123u;
    u32 spin,product,quotient,remainder;
    __asm__ volatile("csrw mtvec,%0"::"r"(vector):"memory");
    __asm__ volatile("csrw mie,%0"::"r"(0x800u):"memory");
    product=multiply_probe(arithmetic_a,arithmetic_b);
    quotient=divide_probe(arithmetic_a,arithmetic_b);
    remainder=remainder_probe(arithmetic_a,arithmetic_b);
    if(product!=0xB17E4A68u||quotient!=0x001003D0u||remainder!=0x00000108u) publish_failure(17u);

    UART_IRQ_EN=7u; UART_BAUD_DIV=16u; UART_CTRL=3u;
    __asm__ volatile("csrw mstatus,%0"::"r"(8u):"memory");
    r[1]=1u;
    wait_counter(&rx_count,1u,1u); r[1]=2u;
    UART_DATA=0xA5u; r[1]=3u;
    wait_counter(&tx_done_count,1u,2u); r[1]=4u;

    UART_IRQ_EN=5u; r[1]=5u;
    wait_counter(&frame_error_count,1u,3u); r[1]=6u;

    __asm__ volatile("csrw mstatus,zero":::"memory");
    r[1]=7u;
    for(spin=0;spin<POLL_LIMIT;++spin)
        if((UART_STATUS&(ST_RX_VALID|ST_RX_OVERRUN))==(ST_RX_VALID|ST_RX_OVERRUN)) break;
    if(spin==POLL_LIMIT) publish_failure(4u);
    r[1]=8u;
    __asm__ volatile("csrw mstatus,%0"::"r"(8u):"memory");
    wait_counter(&rx_count,2u,5u);
    wait_counter(&rx_overrun_count,1u,6u);
    if(last_rx_byte!=0x31u) publish_failure(7u);
    if(combined_rx_overrun_count!=1u) publish_failure(8u);
    r[1]=9u;

    UART_BAUD_DIV=7u; r[1]=10u;
    wait_counter(&config_error_count,1u,9u); r[1]=11u;

    UART_DATA=0x6Du; UART_DATA=0xE7u; r[1]=12u;
    wait_counter(&tx_overrun_count,1u,10u); r[1]=13u;
    for(spin=0;spin<POLL_LIMIT;++spin) if(UART_STATUS&ST_TX_DONE) break;
    if(spin==POLL_LIMIT) publish_failure(11u);
    UART_IRQ_EN=7u;
    wait_counter(&tx_done_count,2u,12u); r[1]=14u;

    if(isr_count!=7u||spurious_irq_count!=0u||rx_count!=2u||tx_done_count!=2u||
       frame_error_count!=1u||rx_overrun_count!=1u||config_error_count!=1u||tx_overrun_count!=1u)
       publish_failure(13u);
    if(UART_IRQ_STATUS&0x3Fu) publish_failure(14u);
    if(UART_STATUS&0xFCu) publish_failure(15u);

    UART_IRQ_EN=5u;
    for(spin=0;banner[spin]!='\\0';++spin) uart_putc((u8)banner[spin]);
    UART_IRQ_STATUS=IRQ_TX_DONE;
    if((UART_IRQ_STATUS&0x3Fu)||(UART_STATUS&0xFCu)) publish_failure(16u);

    r[2]=rx_count; r[3]=tx_done_count; r[4]=frame_error_count;
    r[5]=rx_overrun_count; r[6]=config_error_count; r[7]=tx_overrun_count;
    r[8]=isr_count; r[9]=last_irq_snapshot; r[10]=last_rx_byte;
    r[11]=combined_rx_overrun_count; r[12]=UART_STATUS; r[13]=UART_IRQ_STATUS;
    r[14]=spurious_irq_count; r[15]=product; r[16]=quotient; r[17]=remainder;
    r[1]=15u; r[0]=PASS_MAGIC;
    for (;;) __asm__ volatile("nop");
}
