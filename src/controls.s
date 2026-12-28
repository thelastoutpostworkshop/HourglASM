/* BOOT is sampled once per simulation step. The GPIO stays an input.
 * Return events only on release, so a long hold can become sleep without
 * first toggling pause. All comparisons use unsigned timer deltas. */
.include "layout.inc"
.section .bss
.balign 4
.Lkeys: .space 20
.equ SAMPLE,  0
.equ STABLE,  4
.equ DOWN_AT, 8
.equ PENDING, 12
.equ UP_AT,   16

.section .text
.global button_update
.balign 4
/* a2 pressed, a3 SYSTIMER. Return 0 idle, 1 theme, 2 duration, 3 pause,
 * 4 sleep. A sampling transition must persist across two frames. */
button_update:
    movi    a4, .Lkeys
    l32i    a5, a4, SAMPLE
    s32i    a2, a4, SAMPLE
    bne     a5, a2, .Lidle
    l32i    a5, a4, STABLE
    beq     a5, a2, .Lsame
    s32i    a2, a4, STABLE
    beqz    a2, .Lrelease
    s32i    a3, a4, DOWN_AT
    j       .Lidle
.Lrelease:
    l32i    a5, a4, DOWN_AT
    sub     a5, a3, a5
    movi    a6, 700 * TICKS_MS
    bgeu    a5, a6, .Llong
    l32i    a6, a4, PENDING
    bnez    a6, .Ldouble
    movi    a6, 1
    s32i    a6, a4, PENDING
    s32i    a3, a4, UP_AT
    j       .Lidle
.Lsame:
    bnez    a2, .Lidle
    l32i    a6, a4, PENDING
    beqz    a6, .Lidle
    l32i    a5, a4, UP_AT
    sub     a5, a3, a5
    movi    a6, 350 * TICKS_MS
    bltu    a5, a6, .Lidle
    movi    a2, 1
    j       .Lconsume
.Ldouble:
    movi    a2, 2
    j       .Lconsume
.Llong:
    movi    a2, 3
    movi    a6, 2500 * TICKS_MS
    bltu    a5, a6, .Lconsume
    movi    a2, 4
.Lconsume:
    movi    a5, 0
    s32i    a5, a4, PENDING
    ret
.Lidle:
    movi    a2, 0
    ret

.global controls
.balign 4
controls:
    addi    a1, a1, -16
    s32i    a0, a1, 0
    call0   ticks
    mov     a3, a2
    movi    a2, 0x60004000
    l32i    a2, a2, 0x3c
    extui   a2, a2, 0, 1
    movi    a4, 1
    xor     a2, a2, a4
    call0   button_update
    movi    a8, state
    beqz    a2, .Ldone
    beqi    a2, 2, .Ltime
    beqi    a2, 3, .Lpause
    beqi    a2, 4, .Lsleep
    l32i    a3, a8, PALETTE
    addi    a3, a3, 1
    bnei    a3, THEME_COUNT, 1f
    movi    a3, 0
1:  s32i    a3, a8, PALETTE
    j       .Ldone
.Ltime:
    l32i    a3, a8, PRESET
    addi    a3, a3, 1
    bnei    a3, PRESET_COUNT, 1f
    movi    a3, 0
1:  s32i    a3, a8, PRESET
    call0   new_run
    j       .Ldone
.Lpause:
    l32i    a3, a8, PAUSED
    movi    a4, 1
    xor     a3, a3, a4
    s32i    a3, a8, PAUSED
    j       .Lrebase
.Lsleep:
    call0   power_sleep
    movi    a8, state
.Lrebase:
    call0   ticks
    s32i    a2, a8, LAST_TICK
.Ldone:
    l32i    a0, a1, 0
    addi    a1, a1, 16
    ret
