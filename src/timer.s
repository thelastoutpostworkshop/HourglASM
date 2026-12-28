/* A wrap-safe SYSTIMER clock and rate-controlled neck. Absolute deadlines
 * avoid accumulating rounding error even on the 15-minute preset. */
.include "layout.inc"
.section .rodata
.balign 4
.Lseconds: .word 30, 60, 180, 300, 600, 900

.section .text
.global new_run
.balign 4
/* Refill the chamber above the neck after a preset or physical flip. */
new_run:
    addi    a1, a1, -16
    s32i    a0, a1, 0
    call0   glass_init
    movi    a2, speeds
    movi    a3, speeds + CELLS
    movi    a4, 0
1:  s32i    a4, a2, 0
    addi    a2, a2, 4
    bltu    a2, a3, 1b
    movi    a2, state
    l32i    a3, a2, ORIENT
    s32i    a3, a2, FLOW
    bgez    a3, 3f
    /* Reflect the sand only, leaving the glass highlights in place. */
    movi    a2, cells
    movi    a3, cells + CELLS - 1
2:  l8ui    a5, a2, 0
    addi    a6, a5, -1
    bgeui   a6, LAST_GRAIN, 4f
    s8i     a5, a3, 0
    s8i     a4, a2, 0
4:  addi    a2, a2, 1
    addi    a3, a3, -1
    bltu    a2, a3, 2b
3:  movi    a2, state
    movi    a3, cells
    s32i    a3, a2, BACKDROP
    l32i    a3, a2, MODE
    s32i    a3, a2, HIRES
    beqz    a3, 4f
    call0   fine_init
4:  l32i    a0, a1, 0
    addi    a1, a1, 16
    j       timer_reset
    /* Automatic tabletop reversal keeps the settled pile. */
.global timer_reset
.balign 4
timer_reset:
    movi    a8, state
    movi    a3, 0
    .irp field, TIME_MS, SUB_MS, REST_MS, RELEASED, TARGET, FINISHED, PAUSED, SHAKE
        s32i    a3, a8, \field
    .endr
    movi    a3, .Lseconds
    l32i    a4, a8, PRESET
    addx4   a3, a4, a3
    l32i    a4, a3, 0
    s32i    a4, a8, REMAIN
    movi    a3, 1000
    mull    a4, a4, a3
    s32i    a4, a8, LENGTH_MS
    mov     a9, a0
    call0   ticks
    s32i    a2, a8, LAST_TICK
    mov     a0, a9
    ret

.global timer_update
.balign 4
/* a2 = low 32 bits of the current 16 MHz counter. Sample every frame. */
timer_update:
    movi    a8, state
    l32i    a3, a8, LAST_TICK
    s32i    a2, a8, LAST_TICK
    l32i    a4, a8, MODE
    bnez    a4, .Lexit
    l32i    a4, a8, SCREEN
    bnez    a4, .Lexit
    l32i    a4, a8, PAUSED
    bnez    a4, .Lexit
    sub     a2, a2, a3
    l32i    a4, a8, SUB_MS
    add     a2, a2, a4
    movi    a4, TICKS_MS
    quou    a5, a2, a4
    remu    a2, a2, a4
    s32i    a2, a8, SUB_MS
    l32i    a3, a8, FINISHED
    bnez    a3, .Lsettle
    l32i    a3, a8, TIME_MS
    l32i    a4, a8, LENGTH_MS
    add     a3, a3, a5
    minu    a3, a3, a4
    s32i    a3, a8, TIME_MS
    /* 900000 * 2764 fits in an unsigned word. Cap before multiplying. */
    movi    a6, GRAIN_COUNT
    mull    a6, a3, a6
    quou    a6, a6, a4
    s32i    a6, a8, TARGET
    sub     a4, a4, a3
    movi    a3, 999
    add     a4, a4, a3
    movi    a3, 1000
    quou    a4, a4, a3
    s32i    a4, a8, REMAIN
    bnez    a4, .Lexit
    movi    a3, 1
    s32i    a3, a8, FINISHED
    movi    a3, 0
    s32i    a3, a8, IDLE_MS
.Lexit:
    ret

.Lsettle:
    l32i    a3, a8, FLAT
    beqz    a3, .Lhold
    l32i    a3, a8, CHANGED
    bnez    a3, .Lhold
    l32i    a3, a8, RELEASED
    movi    a4, GRAIN_COUNT
    bltu    a3, a4, .Lhold
    l32i    a3, a8, REST_MS
    add     a3, a3, a5
    s32i    a3, a8, REST_MS
    movi    a4, 1800
    bltu    a3, a4, .Lexit
    l32i    a3, a8, ORIENT
    neg     a3, a3
    s32i    a3, a8, ORIENT
    s32i    a3, a8, FLOW
    j       timer_reset
.Lhold:
    movi    a3, 0
    s32i    a3, a8, REST_MS
    ret
