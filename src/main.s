/* Entered directly by the ESP32-S3 download ROM. All functions use call0.
 * a1 is the stack, a2..a11 are scratch, a12..a15 are callee-saved. */
.include "layout.inc"
.section .text
.global _start
.align 4
_start:
    rsil    a2, 15                  /* No interrupt vectors installed. */
    movi    a1, _stack_top
    movi    a2, _bss_start
    movi    a3, _bss_end
    movi    a4, 0
.Lclear:
    s32i    a4, a2, 0
    addi    a2, a2, 4
    bltu    a2, a3, .Lclear

    movi    a12, state
    call0   panel_init
    call0   imu_init
    s32i    a2, a12, IMU_ID
    call0   glass_init
    call0   draw
    call0   lcd_start
    movi    a2, 70
    call0   delay_ms
    call0   backlight_on

    movi    a13, COLS               /* Last vertical gravity, initially down */
    movi    a14, 0                  /* Quiet ticks in tabletop mode */
.Lloop:
    call0   ticks
    mov     a15, a2
    call0   check_button
    call0   imu_read
    s32i    a2, a12, AX
    s32i    a3, a12, AY
    s32i    a4, a12, AZ
    /* The QMI8658 reports 16384 counts/g. USB-C down is portrait.
     * Ignore shallow inclines to keep the desk demo useful. */
    abs     a4, a2
    abs     a5, a3
    max     a6, a4, a5
    movi    a7, 6554
    blt     a6, a7, .Lflat
    movi    a14, 0
    blt     a5, a4, .Lhorizontal
    movi    a13, COLS
    bgez    a3, 1f
    neg     a13, a13
1:  mov     a3, a2
    mov     a2, a13
    j       .Llean
.Lhorizontal:
    srai    a2, a2, 31
    movi    a7, 1
    or      a2, a2, a7
.Llean:
    /* Approximate the angle by mixing diagonal and straight ticks.
     * Phase advances by 5 mod 8 to distribute diagonal moves. */
    l32i    a7, a12, FRAME
    addx4   a7, a7, a7
    extui   a7, a7, 0, 3
    addi    a7, a7, 1
    mull    a7, a7, a6
    abs     a8, a3
    slli    a8, a8, 3
    blt     a8, a7, .Lneutral
    srai    a3, a3, 31
    movi    a7, 1
    or      a3, a3, a7
    j       .Lstep
.Lflat:
    /* An absent sensor also selects this mode. Reverse after settling. */
    addi    a14, a14, 1
    movi    a7, 80
    blt     a14, a7, 1f
    neg     a13, a13
    movi    a14, 0
1:  mov     a2, a13
.Lneutral:
    movi    a3, 0
.Lstep:
    call0   sand_step
    movi    a3, 0
    movnez  a14, a3, a2
    call0   draw
    l32i    a2, a12, FRAME
    addi    a2, a2, 1
    s32i    a2, a12, FRAME
    addi    a2, a2, -1
    extui   a2, a2, 0, 5
    bnez    a2, .Lwait
    call0   report
.Lwait:
    /* Match the nominal 386 x 900 scan period at 16 MHz. The neck lets
     * one grain per tick through on average, about 60 s for 2764 grains. */
    movi    a4, 386 * 900
1:  call0   ticks
    sub     a2, a2, a15
    bltu    a2, a4, 1b
    j       .Lloop

/* Two consecutive low samples after a high select the next palette. */
.balign 4
check_button:
    movi    a2, 0x60004000
    l32i    a2, a2, 0x3c
    extui   a2, a2, 0, 1
    movi    a3, .Lhistory
    l8ui    a4, a3, 0
    addx2   a4, a4, a2
    extui   a4, a4, 0, 3
    s8i     a4, a3, 0
    bnei    a4, 4, 1f
    movi    a2, state
    l32i    a3, a2, PALETTE
    addi    a3, a3, 1
    bnei    a3, 3, 2f
    movi    a3, 0
2:  s32i    a3, a2, PALETTE
1:  ret

/* SYSTIMER unit 0, 16 ticks/us on ESP32-S3. Unsigned subtraction wraps. */
.global ticks
.align 4
ticks:
    movi    a3, 0x60023000
    movi    a2, (1 << 30)
    s32i    a2, a3, 4
    memw
1:  l32i    a2, a3, 4
    bbci    a2, 29, 1b
    l32i    a2, a3, 0x44
    ret

.global delay_ms
.align 4
delay_ms:
    movi    a4, 16000
    mull    a4, a2, a4
    mov     a6, a0
    call0   ticks
    mov     a5, a2
1:  call0   ticks
    sub     a2, a2, a5
    bltu    a2, a4, 1b
    mov     a0, a6
    ret

.section .bss
.align 4
.global state
state: .space STATE_SIZE
.Lhistory: .space 1
