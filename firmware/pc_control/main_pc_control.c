/* RV32IM C bare-metal PC-control bridge: UART framed requests -> I2C MMIO. */
typedef unsigned int u32;
typedef unsigned short u16;
typedef unsigned char u8;
#define UB 0x40000100u
#define UART_DATA (*(volatile u32 *)(UB+0x00u))
#define UART_STATUS (*(volatile u32 *)(UB+0x04u))
#define UART_BAUD (*(volatile u32 *)(UB+0x08u))
#define UART_CTRL (*(volatile u32 *)(UB+0x0Cu))
#define IB 0x40000000u
#define I2C_CTRL (*(volatile u32 *)(IB+0x00u))
#define I2C_STATUS (*(volatile u32 *)(IB+0x04u))
#define I2C_TXDATA (*(volatile u32 *)(IB+0x08u))
#define I2C_RXDATA (*(volatile u32 *)(IB+0x0Cu))
#define I2C_CLKDIV (*(volatile u32 *)(IB+0x10u))
#define I2C_TARGET (*(volatile u32 *)(IB+0x14u))
#define I2C_CMD (*(volatile u32 *)(IB+0x18u))
#define I2C_IRQ_EN (*(volatile u32 *)(IB+0x1Cu))
#define I2C_IRQ_STATUS (*(volatile u32 *)(IB+0x20u))
#define SOF0 0xA5u
#define SOF1 0x5Au
#define VERSION 1u
#define MAX_PAYLOAD 16u
#define FRAME_MAX 24u
#define CMD_PING 0x01u
#define CMD_INFO 0x02u
#define CMD_READ 0x10u
#define CMD_WRITE 0x11u
#define CMD_STATUS 0x12u
#define OK 0u
#define BAD_LENGTH 1u
#define BAD_ARGUMENT 2u
#define I2C_NACK 3u
#define I2C_TIMEOUT 4u
#define I2C_CONTROLLER 5u
#define UNSUPPORTED 6u
#define BAD_CRC 7u
#define DONE_BIT (1u<<1)
#define NACK_BIT (1u<<2)
#define TIMEOUT_BIT (1u<<3)
#define CMD_ERR_BIT (1u<<4)
#define W1C_MASK 0x1Eu
#define POLL_LIMIT 200000u
#define PARSER_INTERBYTE_TIMEOUT_CYCLES 250000u /* 5 ms at the 50 MHz system clock */

static u8 rx[FRAME_MAX], tx[FRAME_MAX], rx_count, rx_expected, parser_state;
static u32 parser_last_byte_cycle;

static u16 crc16(const u8 *p, u32 n)
{
    u16 c=0xFFFFu; u32 i,b;
    for(i=0;i<n;i++){ c^=(u16)((u16)p[i]<<8); for(b=0;b<8;b++) c=(c&0x8000u)?(u16)((c<<1)^0x1021u):(u16)(c<<1); }
    return c;
}
static void uart_put(u8 v)
{
    u32 n; for(n=0;n<POLL_LIMIT;n++) if((UART_STATUS&1u)==0u) break;
    if(n<POLL_LIMIT) UART_DATA=v;
}
static void uart_write(const u8 *p,u32 n){u32 i;for(i=0;i<n;i++)uart_put(p[i]);}
static void respond(u8 cmd,u8 seq,u8 status,const u8 *data,u8 n)
{
    u8 i; u16 c;
    if(n>MAX_PAYLOAD-1u){status=BAD_LENGTH;n=0;}
    tx[0]=SOF0;tx[1]=SOF1;tx[2]=VERSION;tx[3]=(u8)(cmd|0x80u);tx[4]=seq;tx[5]=(u8)(n+1u);tx[6]=status;
    for(i=0;i<n;i++)tx[7u+i]=data[i];
    c=crc16(&tx[2],(u32)(5u+n));tx[7u+n]=(u8)c;tx[8u+n]=(u8)(c>>8);uart_write(tx,(u32)(9u+n));
}
static u8 i2c_cmd(u32 cmd)
{
    u32 n,s; I2C_STATUS=W1C_MASK;I2C_IRQ_STATUS=W1C_MASK;I2C_CMD=cmd;
    for(n=0;n<POLL_LIMIT;n++){s=I2C_STATUS;if(s&DONE_BIT){if(s&TIMEOUT_BIT)return I2C_TIMEOUT;if(s&CMD_ERR_BIT)return I2C_CONTROLLER;if(s&NACK_BIT)return I2C_NACK;return OK;}}
    return I2C_TIMEOUT;
}
static void stop_best_effort(void){(void)i2c_cmd(2u);}
static u8 prepare_i2c(u8 address)
{
    if(address>0x7Fu)return BAD_ARGUMENT;
    I2C_IRQ_EN=0u;I2C_CTRL=1u;I2C_CLKDIV=249u;I2C_TARGET=address;return OK;
}
static u8 read_reg(u8 address,u8 reg,u8 *value)
{
    u8 s=prepare_i2c(address);if(s!=OK)return s;
    if((s=i2c_cmd(1u))!=OK)goto fail;
    if((s=i2c_cmd(5u))!=OK)goto fail;
    I2C_TXDATA=reg;if((s=i2c_cmd(3u))!=OK)goto fail;
    if((s=i2c_cmd(1u))!=OK)goto fail;
    if((s=i2c_cmd(6u))!=OK)goto fail;
    if((s=i2c_cmd(4u))!=OK)goto fail;
    *value=(u8)I2C_RXDATA;
    if((s=i2c_cmd(2u))!=OK)goto fail;
    return OK;
fail: stop_best_effort();return s;
}
static u8 write_reg(u8 address,u8 reg,u8 value)
{
    u8 s=prepare_i2c(address);if(s!=OK)return s;
    if((s=i2c_cmd(1u))!=OK)goto fail;
    if((s=i2c_cmd(5u))!=OK)goto fail;
    I2C_TXDATA=reg;if((s=i2c_cmd(3u))!=OK)goto fail;
    I2C_TXDATA=value;if((s=i2c_cmd(3u))!=OK)goto fail;
    if((s=i2c_cmd(2u))!=OK)goto fail;
    return OK;
fail: stop_best_effort();return s;
}
static void dispatch(u8 cmd,u8 seq,const u8 *p,u8 len)
{
    u8 out[MAX_PAYLOAD-1u],status=OK,n=0,value;
    switch(cmd){
    case CMD_PING: if(len)status=BAD_LENGTH; break;
    case CMD_INFO:
        if(len){status=BAD_LENGTH;break;}
        out[0]=VERSION;out[1]=54u;out[2]=7u;out[3]=MAX_PAYLOAD;out[4]=1u;n=5u;break;
    case CMD_READ:
        if(len!=2u){status=BAD_LENGTH;break;}
        if(p[0]>0x7Fu){status=BAD_ARGUMENT;break;}
        status=read_reg(p[0],p[1],&value);if(status==OK){out[0]=value;n=1u;}break;
    case CMD_WRITE:
        if(len!=3u){status=BAD_LENGTH;break;}
        if(p[0]>0x7Fu){status=BAD_ARGUMENT;break;}
        status=write_reg(p[0],p[1],p[2]);break;
    case CMD_STATUS:
        if(len){status=BAD_LENGTH;break;}
        out[0]=(u8)I2C_STATUS;out[1]=(u8)I2C_IRQ_STATUS;out[2]=(u8)UART_STATUS;n=3u;break;
    default: status=UNSUPPORTED;break;
    }
    respond(cmd,seq,status,out,n);
}
static void complete_frame(void)
{
    u8 len=rx[5],cmd=rx[3],seq=rx[4];
    u16 got=(u16)rx[6u+len]|(u16)((u16)rx[7u+len]<<8);
    if(rx[2]!=VERSION){respond(cmd,seq,UNSUPPORTED,(const u8*)0,0u);return;}
    if(got!=crc16(&rx[2],(u32)(4u+len))){respond(cmd,seq,BAD_CRC,(const u8*)0,0u);return;}
    dispatch(cmd,seq,&rx[6],len);
}
static void parser_reset(void)
{
    rx_count=0;
    rx_expected=0;
    parser_state=0;
    parser_last_byte_cycle=0;
}

static void parser_check_timeout(u32 now)
{
    if(parser_state!=0u &&
       (u32)(now-parser_last_byte_cycle)>=PARSER_INTERBYTE_TIMEOUT_CYCLES)
        parser_reset();
}

static void parser_byte(u8 v,u32 now)
{
    if(parser_state==0u){
        if(v==SOF0){
            rx[0]=v;rx_count=1;parser_state=1;
            parser_last_byte_cycle=now;
        }
        return;
    }
    parser_last_byte_cycle=now;
    if(parser_state==1u){
        if(v==SOF1){rx[1]=v;rx_count=2;parser_state=2;}
        else if(v==SOF0){rx[0]=v;rx_count=1;parser_last_byte_cycle=now;}
        else parser_reset();
        return;
    }
    if(rx_count>=FRAME_MAX){parser_reset();return;}
    rx[rx_count++]=v;
    if(rx_count==6u){if(rx[5]>MAX_PAYLOAD){parser_reset();return;}rx_expected=(u8)(8u+rx[5]);}
    if(rx_expected&&rx_count==rx_expected){complete_frame();parser_reset();}
}

static inline u32 read_cycle_counter(void)
{
    u32 value;
    __asm__ volatile("rdcycle %0" : "=r"(value));
    return value;
}

int main(void)
{
    UART_BAUD=434u;UART_CTRL=3u;I2C_IRQ_EN=0u;I2C_CTRL=1u;parser_reset();
    for(;;){
        u32 now;
        if(parser_state!=0u){
            now=read_cycle_counter();
            parser_check_timeout(now);
        }
        if(UART_STATUS&(1u<<2)){
            u8 b=(u8)UART_DATA;
            now=read_cycle_counter();
            parser_byte(b,now);
        }
    }
}
