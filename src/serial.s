/* USB Serial/JTAG. Rotate short lines to stay inside one packet
 * without blocking either core when the host is disconnected. */
.include "layout.inc"
.section .rodata
.Lboot: .ascii "BT e=0000 c=0000 s=00000000 a=0000 b=0000 r=0000 d=0000\r\n\0"
.Lperf: .ascii "FX m=00 u=00 l=00 x=00 f=00 a=00 b=00 p=00 w=00 q=00\r\n\0"
.Lhealth: .ascii "HG f=0000 n=0000 t=0000 i=00 d=00 v=00 c=00 r=0000\r\n\0"
.Lui: .ascii "UI p=00 s=0000 b=0000 h=00 z=00 e=00 k=0000 g=0000 a=00\r\n\0"
.ifdef CHECK
.Ltest: .ascii "CHECK id=0000 page_us=0000\r\n\0"
.endif

.section .bss
.balign 4
.Lfields: .space 40
.Lclock:  .space 32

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
    movi    a4, page_ticks
    l32i    a4, a4, 0
    srli    a4, a4, 4
    s32i    a4, a2, 4
    movi    a3, .Ltest
    j       .Lemit
.endif
/* Capture clock guard results before MSPI is configured for PSRAM.
 * a3 = cpu_fast reason. Nothing here changes a peripheral. */
.global boot_trace
.balign 4
boot_trace:
    movi    a2, .Lclock
    s32i    a3, a2, 0
    movi    a4, 0x600c0000
    l32i    a5, a4, 0x10
    s32i    a5, a2, 4
    l32i    a5, a4, 0x60
    extui   a6, a5, 16, 16
    s32i    a6, a2, 8
    s32i    a5, a2, 12
    movi    a4, 0x60003000
    l32i    a5, a4, 0x14
    extui   a5, a5, 16, 16
    s32i    a5, a2, 16
    movi    a4, 0x60002000
    l32i    a5, a4, 0x14
    extui   a5, a5, 16, 16
    s32i    a5, a2, 20
    movi    a4, 0x60008000
    l32i    a5, a4, 0
    s32i    a5, a2, 24
    l32i    a5, a4, 0x1fc
    extui   a5, a5, 13, 6
    s32i    a5, a2, 28
    ret
.global report
.balign 4
report:
    movi    a2, .Lfields
    movi    a8, state
    l32i    a3, a8, FRAME
    bnei    a3, 1, 1f
    movi    a2, .Lclock
    movi    a3, .Lboot
    j       .Lemit
1:  bbci    a3, 4, .Lnormal
    bbci    a3, 5, .Lcontrols
    put MODE, 0
    put MATERIAL, 1
    put BRIGHT, 2
    put SCREEN, 3
    put RATE, 4
    put LOAD0, 5
    put LOAD1, 6
    movi    a4, psram_status
    l32i    a5, a4, 0
    s32i    a5, a2, 28
    put SAVED, 8
    put FAST, 9
    movi    a3, .Lperf
    j       .Lemit
.Lnormal:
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
