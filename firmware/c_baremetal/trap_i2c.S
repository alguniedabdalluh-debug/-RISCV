    .section .trap, "ax", @progbits
    .globl trap_entry
    .type trap_entry, @function
    .option norvc
    .option norelax
trap_entry:
    addi    sp, sp, -16
    sw      t0, 0(sp)
    sw      t1, 4(sp)
    lui     t0, 0x40000
    addi    t1, zero, 2
    sw      t1, 32(t0)
    nop
    nop
    nop
    lw      t0, 0(sp)
    lw      t1, 4(sp)
    addi    sp, sp, 16
    mret
    .size trap_entry, .-trap_entry
