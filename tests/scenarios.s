/* RAM-only firmware checks. No test data is present in a normal build.
 * Run after BSS initialization and before reading any physical buttons.
 * A failed check immediately returns its ID in a2. Zero means success.
 */
.include "layout.inc"

.section .rodata
.balign 4
.Ldurations:
    .word 30000, 60000, 180000, 300000, 600000, 900000

/* Debounced press/release samples. Each record is ms since the beginning
 * of this test, raw pressed value and expected event. The first short
 * press straddles the 32-bit clock wrap during the double-click window. */
.macro sample ms, pressed, event=0
    .short \ms
    .byte \pressed, \event
.endm
.Lbuttons:
    sample    0, 0
    sample   20, 1               /* Contact bounce, no action */
    sample   40, 0
    sample   60, 0
    sample  100, 1
    sample  120, 1
    sample  180, 0
    sample  200, 0
    sample  520, 0               /* Too early for a short press */
    sample  560, 0, 1            /* Theme */
    sample  580, 0
    sample  700, 1
    sample  720, 1
    sample  800, 0
    sample  820, 0
    sample  900, 1
    sample  920, 1
    sample 1000, 0
    sample 1020, 0, 2            /* Duration */
    sample 1500, 0               /* No delayed single press */
    sample 1600, 1
    sample 1620, 1
    sample 2400, 1
    sample 2460, 0
    sample 2480, 0, 3            /* Pause */
    sample 2900, 0
    sample 3000, 1
    sample 3020, 1
    sample 4000, 1
    sample 5700, 1
    sample 5800, 0
    sample 5820, 0, 4            /* Sleep request, without actually sleeping */
    sample 6300, 0
.Lbuttons_end:

.section .text
/* Assertions clobber a2, a10, a11. Timer IDs add 16 * preset index.
 * The common epilogue can be reached from any inline check. */
.macro expect_reg field, expected, id, failure=.Lreturn
    l32i    a10, a12, \field
    beq     a10, \expected, 1f
    movi    a2, \id
    j       \failure
1:
.endm
.macro expect field, value, id, failure=.Lreturn
    movi    a11, \value
    expect_reg \field, a11, \id, \failure
.endm
.macro put field, value
    movi    a2, \value
    s32i    a2, a12, \field
.endm
.macro advance delta
    movi    a2, \delta
    add     a14, a14, a2
    mov     a2, a14
    call0   timer_update
.endm

.global run_checks
.type run_checks, @function
.balign 4
run_checks:
    addi    a1, a1, -32
    s32i    a0, a1, 0
    s32i    a12, a1, 4
    s32i    a13, a1, 8
    s32i    a14, a1, 12
    s32i    a15, a1, 16
    movi    a12, state

    /* Gesture failure IDs start at 160 and advance by one per sample. */
    movi    a13, .Lbuttons
    movi    a14, .Lbuttons_end
    movi    a15, 160
.Lsample:
    l16ui   a3, a13, 0
    movi    a4, TICKS_MS
    mull    a3, a3, a4
    movi    a4, 0xffb00000
    add     a3, a3, a4
    l8ui    a2, a13, 2
    call0   button_update
    l8ui    a3, a13, 3
    beq     a2, a3, 1f
    mov     a2, a15
    j       .Lreturn
1:  addi    a13, a13, 4
    addi    a15, a15, 1
    bltu    a13, a14, .Lsample

    /* a13 = preset, a14 = injected low SYSTIMER, a15 = expected ms.
     * IDs 1..15 plus 16 * preset index identify the exact failed check. */
    put ORIENT, COLS
    put FLAT, 0
    movi    a13, 0
.Lpreset:
    s32i    a13, a12, PRESET
    movi    a15, .Ldurations
    addx4   a15, a13, a15
    l32i    a15, a15, 0
    put RELEASED, 17
    put PAUSED, 1
    call0   timer_reset
    expect_reg LENGTH_MS, a15, 1, .Ltimer_fail
    expect TIME_MS, 0, 2, .Ltimer_fail
    movi    a2, 1000
    quou    a3, a15, a2
    expect_reg REMAIN, a3, 3, .Ltimer_fail
    expect TARGET, 0, 4, .Ltimer_fail
    expect PAUSED, 0, 5, .Ltimer_fail
    expect RELEASED, 0, 6, .Ltimer_fail

    /* A 1/4 ms update, ten paused seconds, then a 3/4 ms update. */
    movi    a14, -2000
    s32i    a14, a12, LAST_TICK
    advance 4000
    expect SUB_MS, 4000, 7, .Ltimer_fail
    put PAUSED, 1
    advance (10000*TICKS_MS)
    expect TIME_MS, 0, 8, .Ltimer_fail
    expect SUB_MS, 4000, 9, .Ltimer_fail
    put PAUSED, 0
    advance 12000
    expect TIME_MS, 1, 10, .Ltimer_fail
    expect FINISHED, 0, 11, .Ltimer_fail

    /* Ten-second marks through the exact deadline, including multiple
     * wraps at 10 and 15 minutes. Calculate the target in whole seconds
     * to keep the test independent of the firmware's millisecond math. */
    movi    a3, 0
    s32i    a3, a1, 20
    advance (9999*TICKS_MS)
.Lmark:
    movi    a3, 10000
    l32i    a4, a1, 20
    add     a4, a4, a3
    s32i    a4, a1, 20
    expect_reg TIME_MS, a4, 12, .Ltimer_fail
    movi    a3, 1000
    quou    a5, a4, a3
    quou    a6, a15, a3
    movi    a7, GRAIN_COUNT
    mull    a7, a7, a5
    quou    a7, a7, a6
    expect_reg TARGET, a7, 13, .Ltimer_fail
    sub     a7, a6, a5
    expect_reg REMAIN, a7, 14, .Ltimer_fail
    movi    a3, 1
    movi    a8, 0
    movnez  a3, a8, a7
    expect_reg FINISHED, a3, 15, .Ltimer_fail
    beq     a4, a15, .Lnext_preset
    advance (10000*TICKS_MS)
    j       .Lmark
.Ltimer_fail:
    slli    a3, a13, 4
    add     a2, a2, a3
    j       .Lreturn
.Lnext_preset:
    addi    a13, a13, 1
    beqi    a13, PRESET_COUNT, .Lsettled
    j       .Lpreset

.Lsettled:
    /* The timer expired, but the pile must settle before auto-reversal. */
    put FLAT, 1
    put RELEASED, GRAIN_COUNT
    put CHANGED, 1
    advance (2000*TICKS_MS)
    expect FINISHED, 1, 96
    expect TIME_MS, 900000, 97
    put CHANGED, 0
    advance (1799*TICKS_MS)
    expect ORIENT, COLS, 98
    advance TICKS_MS
    expect ORIENT, -COLS, 99
    expect TIME_MS, 0, 100
    expect FINISHED, 0, 101
    put FLAT, 0

    /* Exercise the actual collision grid and draw's live counts. Keep a
     * test-only snapshot of one chamber for the flip and shake checks. */
    put PRESET, 0
    put ORIENT, COLS
    put PALETTE, 0
    put HUD_FLIP, 0
    put FRAME, 42
    call0   new_run
    call0   draw
    expect TOTAL, GRAIN_COUNT, 102
    expect UPPER, GRAIN_COUNT, 103
    movi    a3, cells
    movi    a4, .Loriginal
    movi    a5, cells + MID * COLS
.Lsave:
    l32i    a6, a3, 0
    s32i    a6, a4, 0
    addi    a3, a3, 4
    addi    a4, a4, 4
    bltu    a3, a5, .Lsave

    /* A synthetic kick must change the pile without crossing the waist. */
    call0   scatter
    call0   draw
    expect TOTAL, GRAIN_COUNT, 104
    expect UPPER, GRAIN_COUNT, 105
    movi    a3, cells
    movi    a4, .Loriginal
    movi    a5, cells + MID * COLS
.Lchanged:
    l32i    a6, a3, 0
    l32i    a7, a4, 0
    bne     a6, a7, .Ltilt
    addi    a3, a3, 4
    addi    a4, a4, 4
    bltu    a3, a5, .Lchanged
    movi    a2, 106
    j       .Lreturn
.Ltilt:
    movi    a2, 1
    movi    a3, -1
    call0   sand_step
    bnez    a2, 1f
    movi    a2, 107
    j       .Lreturn
1:  call0   draw
    expect TOTAL, GRAIN_COUNT, 108
    expect UPPER, GRAIN_COUNT, 109
    movi    a2, -1
    movi    a3, 1
    call0   sand_step
    bnez    a2, 1f
    movi    a2, 110
    j       .Lreturn
1:  call0   draw
    expect TOTAL, GRAIN_COUNT, 111
    expect UPPER, GRAIN_COUNT, 112
    expect RELEASED, 0, 113

    /* On a flip, every original grain must reappear in the reflected
     * cell, with exactly its old shade. The frame does not rotate. */
    put ORIENT, -COLS
    put HUD_FLIP, 1
    put PALETTE, (THEME_COUNT-1)
    call0   new_run
    call0   draw
    expect TOTAL, GRAIN_COUNT, 114
    expect UPPER, 0, 115
    movi    a3, .Loriginal
    movi    a4, cells + CELLS - 1
    movi    a5, .Loriginal + MID * COLS
.Lmirror:
    l8ui    a6, a3, 0
    addi    a7, a6, -1
    bgeui   a7, LAST_GRAIN, 1f
    l8ui    a7, a4, 0
    beq     a6, a7, 1f
    movi    a2, 116
    j       .Lreturn
1:  addi    a3, a3, 1
    addi    a4, a4, -1
    bltu    a3, a5, .Lmirror

    /* On the 30-second preset, no grain is due after 10 ms and exactly
     * one is due after 15 ms. Hold the target still for six more sweeps
     * to catch leakage from either direction. */
    movi    a13, -COLS
.Ldirection:
    movi    a14, -80000
    s32i    a14, a12, LAST_TICK
    advance (10*TICKS_MS)
    expect TARGET, 0, 117, .Lgate_fail
    mov     a2, a13
    movi    a3, 0
    call0   sand_step
    expect RELEASED, 0, 118, .Lgate_fail
    advance (5*TICKS_MS)
    expect TARGET, 1, 119, .Lgate_fail
    movi    a15, 7
.Lflow:
    s32i    a15, a12, FRAME
    mov     a2, a13
    movi    a3, 0
    call0   sand_step
    addi    a15, a15, -1
    bnez    a15, .Lflow
    call0   draw
    expect RELEASED, 1, 120, .Lgate_fail
    expect TOTAL, GRAIN_COUNT, 121, .Lgate_fail
    bgez    a13, .Ldown
    expect UPPER, 1, 122
    put HUD_FLIP, 0
    put PALETTE, 1
    put ORIENT, COLS
    call0   new_run
    movi    a13, COLS
    j       .Ldirection
.Lgate_fail:
    bltz    a13, .Lreturn
    addi    a2, a2, 6             /* 123..127 for positive gravity */
    j       .Lreturn
.Ldown:
    expect UPPER, (GRAIN_COUNT-1), 128

    /* Regression for the fast preset. A fast incoming grain two rows
     * before the neck cannot jump over a closed gate, in either direction. */
    movi    a13, COLS
.Lfast:
    s32i    a13, a12, ORIENT
    call0   new_run
    movi    a3, cells + MID * COLS + 39
    sub     a4, a3, a13
    movi    a5, 0
    s8i     a5, a4, 0
    movi    a4, speeds + MID * COLS + 39
    sub     a4, a4, a13
    sub     a4, a4, a13
    movi    a5, 3
    s8i     a5, a4, 0
    mov     a2, a13
    movi    a3, 0
    call0   sand_step
    movi    a3, cells + MID * COLS + 39
    sub     a4, a3, a13
    l8ui    a5, a4, 0
    bnez    a5, 1f
    movi    a2, 129
    j       .Lreturn
1:  l8ui    a5, a3, 0
    beqz    a5, 2f
    movi    a2, 130
    j       .Lreturn
2:  expect RELEASED, 0, 131
    neg     a13, a13
    bltz    a13, .Lfast

    /* A brief jolt is not a flip. Two impulses start one burst, and a
     * sustained opposite Y sample starts a new run with rotating digits. */
    put ORIENT, COLS
    put HUD_FLIP, 0
    put AX, 0
    put AY, 16384
    put AZ, 0
    call0   new_run
    call0   motion
    expect FLOW, COLS, 132
    put AX, 20000
    call0   motion
    expect SHAKES, 0, 133
    put AX, -20000
    call0   motion
    expect SHAKES, 1, 134
    expect SHAKE, 7, 135
    expect ORIENT, COLS, 136
    put AX, 0
    put AY, -16384
    movi    a13, 24
.Lturn:
    call0   motion
    addi    a13, a13, -1
    bnez    a13, .Lturn
    expect ORIENT, -COLS, 137
    expect HUD_FLIP, 1, 138
    expect TIME_MS, 0, 139
    call0   render_submit
    call0   render_wait
    expect UPPER, 0, 140
    expect TOTAL, GRAIN_COUNT, 141
    movi    a3, core_status
    l32i    a3, a3, 0
    movi    a2, 142
    beqz    a3, .Lreturn
    movi    a2, 0
.Lreturn:
    l32i    a15, a1, 16
    l32i    a14, a1, 12
    l32i    a13, a1, 8
    l32i    a12, a1, 4
    l32i    a0, a1, 0
    addi    a1, a1, 32
    ret
.size run_checks, . - run_checks

.section .bss
.balign 4
.Loriginal:
    .space MID * COLS
