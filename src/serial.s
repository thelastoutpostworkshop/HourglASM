/* USB Serial/JTAG. Alternate two short lines to stay inside one packet
 * without blocking either core when the host is disconnected. */
.include "layout.inc"
.section .rodata
.Lhealth: .ascii "HG f=0000 n=0000 t=0000 i=00 d=00 v=00 c=00 r=0000\r\n\0"
.Lui: .ascii "UI p=00 s=0000 b=0000 h=00 z=00 e=00 k=0000 g=0000 a=00\r\n\0"
.ifdef CHECK
.Ltest: .ascii "CHECK id=00\r\n\0"
.endif

.section .bss
.balign 4
.Lfields: .space 36

.section .text
.macro put field, index
    l32i    a5, a8, \field
    s32i    a5, a2, \index * 4
.endm
.ifdef CHECK
.global report_check
.balign 4
report_check:
    mov     a4, a2
    movi    a2, .Lfields
    s32i    a4, a2, 0
    movi    a3, .Ltest
    j       .Lemit
.endif
.global report
.balign 4
report:
    movi    a2, .Lfields
    movi    a8, state
    l32i    a3, a8, FRAME
    bbsi    a3, 4, .Lcontrols
    movi    a3, 0x6003f000
    l32i    a4, a3, 0x68
    s32i    a4, a8, DMA_RAW
    s32i    a4, a3, 0x74
    movi    a3, 0x60041000
    l32i    a4, a3, 0x68
    s32i    a4, a8, VSYNC
    s32i    a4, a3, 0x70
    memw
    put FRAME, 0
    put TOTAL, 1
    put UPPER, 2
    put IMU_ID, 3
    put DMA_RAW, 4
    put VSYNC, 5
    movi    a4, core_status
    l32i    a5, a4, 0
    s32i    a5, a2, 24
    movi    a4, rendered_frames
    l32i    a5, a4, 0
    s32i    a5, a2, 28
    movi    a3, .Lhealth
    j       .Lemit
.Lcontrols:
    put PRESET, 0
    put REMAIN, 1
    put BATTERY, 2
    put PALETTE, 3
    put PAUSED, 4
    put FINISHED, 5
    put SHAKES, 6
    put RELEASED, 7
    put FLOW, 8
    movi    a3, .Lui
.Lemit:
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
