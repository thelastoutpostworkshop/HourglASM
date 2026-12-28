/* USB Serial/JTAG is already configured by the ROM loader.
 * Keep each line under 64 bytes. Skip a busy endpoint rather than stall. */
.include "layout.inc"
.section .rodata
.Lline:
    .ascii "HG f=0000 n=0000 t=0000 xyz=0000,0000,0000 i=00 d=00 v=00\r\n\0"

.section .text
.global report
.balign 4
report:
    movi    a2, state
    movi    a3, 0x6003f000
    l32i    a4, a3, 0x68          /* GDMA TX0 raw events */
    s32i    a4, a2, DMA_RAW
    s32i    a4, a3, 0x74
    movi    a3, 0x60041000
    l32i    a4, a3, 0x68          /* LCD_CAM raw events */
    s32i    a4, a2, VSYNC
    s32i    a4, a3, 0x70
    memw
    movi    a3, .Lline
    movi    a4, 0x60038000
    l32i    a5, a4, 4
    bbci    a5, 1, .Lbusy
    /* Each run of zeros in the template consumes one state word. */
.Lnext:
    l8ui    a5, a3, 0
    beqz    a5, .Lflush
    movi    a6, '0'
    bne     a5, a6, .Lsend
    l32i    a7, a2, 0
    addi    a2, a2, 4
    l8ui    a8, a3, 2
    movi    a9, 4
    beq     a8, a6, .Lhex
    movi    a9, 2
    slli    a7, a7, 8
.Lhex:
    extui   a5, a7, 12, 4
    blti    a5, 10, 1f
    addi    a5, a5, 7
1:  addi    a5, a5, '0'
    s32i    a5, a4, 0
    memw
    slli    a7, a7, 4
    addi    a3, a3, 1
    addi    a9, a9, -1
    bnez    a9, .Lhex
    j       .Lnext
.Lsend:
    s32i    a5, a4, 0
    memw
    addi    a3, a3, 1
    j       .Lnext
.Lflush:
    movi    a5, 1
    s32i    a5, a4, 4
    memw
.Lbusy:
    ret
