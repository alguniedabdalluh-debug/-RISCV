# مخططات معمارية RISC-V + I2C MMIO

> المخططات التالية تصورية على مستوى الوحدات، وليست netlist أو pinout فعليًا.

## Top-level architecture — conceptual current digital system
```mermaid
flowchart LR
  ROM[Instruction ROM] --> CPU[RV32 Single-Cycle Core]
  CPU <--> RAM[Data RAM]
  CPU <--> DEC[MMIO Decode]
  DEC <--> I2C[I2C Master]\n  DEC <--> UART[UART MMIO]\n  UART --> IRQ[Combined IRQ]
  I2C <--> BFM[Sensor BFM]
  I2C --> IRQ
  IRQ --> CSR[Machine CSR / Trap]
  CSR --> CPU
```

## Core datapath
```mermaid
flowchart TD
  PC[PC] --> IF[Instruction Fetch]
  IF --> DEC[Decode / Control]
  DEC --> RF[Register File]
  RF --> ALU[ALU / Branch]
  RF --> MUL[Booth Radix-4]
  RF --> DIV[Divide / Remainder]
  ALU --> WB[Writeback]
  MUL --> WB
  DIV --> WB
  ALU --> MEM[Load / Store]
  MEM --> WB
  CSR[Machine CSR / Trap] <--> DEC
  IRQ[IRQ Synchronizer] --> CSR
  WB --> RF
  ALU --> NPC[Next PC]
  NPC --> PC
```

## I2C FSM state families
```mermaid
stateDiagram-v2
  [*] --> IDLE
  IDLE --> START: START
  START --> WRITE: address / data
  WRITE --> ACK_WAIT
  ACK_WAIT --> WRITE: next byte
  ACK_WAIT --> READ: read command
  READ --> MASTER_ACK
  MASTER_ACK --> READ: more bytes
  WRITE --> RESTART: repeated START
  READ --> STOP
  WRITE --> STOP
  RESTART --> WRITE
  STOP --> IDLE
  START --> TIMEOUT: stretch timeout
  WRITE --> TIMEOUT: stretch timeout
  READ --> TIMEOUT: stretch timeout
  TIMEOUT --> IDLE
```

## CPU / sensor / interrupt sequence
```mermaid
sequenceDiagram
  participant CPU
  participant I2C as I2C MMIO
  participant Sensor as Sensor BFM
  participant CSR as Machine CSR
  CPU->>I2C: Configure and START, address 0x50
  I2C->>Sensor: Write register pointer 0x02
  CPU->>I2C: Repeated START, read
  Sensor-->>I2C: Return 0x5A
  I2C-->>CPU: RXDATA
  I2C-->>CSR: DONE IRQ
  CSR-->>CPU: MEIP / mcause 0x8000000B
  CPU->>I2C: Clear IRQ W1C
  CPU->>CSR: MRET
```

## MMIO register map
| Offset | Register |
| --- | --- |
| +0x00 | CTRL |
| +0x04 | STATUS |
| +0x08 | TXDATA |
| +0x0C | RXDATA |
| +0x10 | CLKDIV |
| +0x14 | TARGET |
| +0x18 | CMD |
| +0x1C | IRQ_EN |
| +0x20 | IRQ_STATUS |

Base address: `0x40000000`. Sensor BFM: address `0x50`, register `0x02` returns `0x5A`.

## Limits
54 matrix entries (40 RV32I including FENCE + 8 RV32M + 6 Zicsr); MRET additional, FENCE.I unsupported. Not RISC-V ACT certified. UART unit passes, but CPU-driven UART firmware/ISR and PC host protocol remain open. Diagrams are conceptual; no board pinout, Quartus Fitter, TimeQuest, or physical I2C measurement is included. Diagrams are conceptual; no board pinout, Quartus Fitter, TimeQuest, or physical I2C measurement is included.
