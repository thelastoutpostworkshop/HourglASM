/* RAM-only firmware checks. No test data is present in a normal build.
 * Run after BSS initialization. Keep BOOT released for idle detection.
 * A failed check immediately returns its ID in a2. Zero means success.
 */
.include "layout.inc"
.equ FINE_GRAINS, 4 * GRAIN_COUNT
.equ SAVERS, 7
/* The last 64 KiB page is test scratch. Keep internal RAM available for
 * the two scanout buffers. Every use follows the PSRAM check. */
.equ .Loriginal, 0x3cff0000

.section .rodata
.balign 4
.Ldurations:
    .word 30000, 60000, 180000, 300000, 600000, 900000

/* Debounced press/release samples. Each record is ms since the beginning
 * of this test, raw pressed value and expected event. The first short
 * press straddles the 32-bit clock wrap during the double-click window. */
.set sample_count, 0
.macro sample ms, pressed, event=0
    .set sample_count, sample_count + 1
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
    /* Two consecutive readings establish each edge. Duration runs from
     * the second press sample to the second release sample. */
    .macro hold start, duration, event
        sample (\start - 20), 1
        sample \start, 1
        sample (\start + \duration - 20), 0
        sample (\start + \duration), 0, \event
    .endm
    hold     1620,  699, 0
    sample   2668, 0              /* Still pending at 349 ms. */
    sample   2669, 0, 1           /* Single at exactly 350 ms. */
    hold     3000,  700, 3
    hold     4000, 1449, 3
    hold     6000, 1450, 5
    hold     8000, 2499, 5
    hold    11000, 2500, 4        /* Recognize sleep without entering it. */
.Lbuttons_end:
.if sample_count > 46
    .error "Button IDs overlap the saver checks"
.endif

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

.macro event code
    movi    a2, \code
    call0   ui_event
.endm
.macro tilt x
    put AX, \x
    event 0
.endm
.macro present_frame
    call0   render_submit
    call0   render_wait
    call0   present
.endm
.macro require_word addr, value, id
    movi    a2, \addr
    l32i    a3, a2, 0
    movi    a4, \value
    beq     a3, a4, 1f
    movi    a2, \id
    j       .Lreturn
1:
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

    /* Require the board's mapped-memory boot test, then exercise both
     * bounds checks and a valid writeback spanning two cache lines. */
    require_word psram_status, 1, 143
    movi    a2, EXT_GRID
    movi    a3, 0
    call0   psram_writeback
    beqz    a2, 1f
    movi    a2, 144
    j       .Lreturn
1:  movi    a2, 0x3cfffffc
    movi    a3, 5
    call0   psram_writeback
    beqz    a2, 1f
    movi    a2, 145
    j       .Lreturn
1:  movi    a2, .Loriginal + 28
    movi    a3, 8
    call0   psram_writeback
    bnez    a2, 1f
    movi    a2, 146
    j       .Lreturn

    /* Gesture IDs 160..205 advance by one per sample. */
1:  put MODE, 0
    put SCREEN, 0
    put MATERIAL, 0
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
    require_word core_status, 1, 142

    /* Opening the menu must stop a running timer. A pre-existing tilt is
     * ignored until the device returns to centre. Test both boundaries,
     * hysteresis between them and exactly one step per excursion. */
    put CURSOR, 0
    put ORIENT, COLS
    put HUD_FLIP, 0
    put PALETTE, (THEME_COUNT - 1)
    event 5
    expect SCREEN, 1, 147
    l32i    a14, a12, LAST_TICK
    advance (2000*TICKS_MS)
    expect TIME_MS, 0, 148
    tilt 12000
    expect CURSOR, 0, 149
    tilt 0
    tilt -5599
    expect CURSOR, 0, 150
    tilt -5600
    expect CURSOR, (MENU_COUNT - 1), 151
    tilt -12000
    expect CURSOR, (MENU_COUNT - 1), 152
    tilt 2300
    tilt 12000
    expect CURSOR, (MENU_COUNT - 1), 153
    tilt 2299
    tilt 5600
    expect CURSOR, 0, 154
    event 1                       /* Select Free Play, deferred until close. */
    expect MODE, 1, 155
    expect RESTART, 1, 156
    expect HIRES, 0, 157

    /* UI rendering must not touch live pixels until present. Check the
     * same property on navigation, with the IMU still changing at rest. */
    call0   .Lfingerprint
    mov     a14, a2
    call0   render_submit
    call0   render_wait
    expect PAGE_PALETTE, ui_palette, 256
    call0   .Lfingerprint
    beq     a2, a14, 1f
    movi    a2, 257
    j       .Lreturn
1:  call0   present
    expect PAGE_PALETTE, 0, 258
    call0   .Lfingerprint
    mov     a14, a2
    put FRAME, 500
    put AX, 900
    call0   render_submit
    call0   render_wait
    expect PAGE_PALETTE, 0, 259

    /* Visit every cursor position twice, including the wrap. No
     * text or highlight is allowed to leak into the previous frame. */
    movi    a13, 24
.Lpages:
    event 2
    call0   render_submit
    call0   render_wait
    expect PAGE_PALETTE, ui_palette, 260
    call0   .Lfingerprint
    beq     a2, a14, 1f
    movi    a2, 261
    j       .Lreturn
1:  call0   present
    call0   .Lfingerprint
    bne     a2, a14, 1f
    movi    a2, 262
    j       .Lreturn
1:  mov     a14, a2
    addi    a13, a13, -1
    bnez    a13, .Lpages

    /* The indexed staging page and the displayed full-width text must
     * agree for all 32,800 dots. A banner must restore the same page. */
    put GESTURE, 1
    present_frame
    call0   .Lfingerprint
    bne     a2, a14, 1f
    movi    a2, 263
    j       .Lreturn
1:  put GESTURE, 0
    present_frame
    call0   .Lfingerprint
    beq     a2, a14, 1f
    movi    a2, 264
    j       .Lreturn
1:  movi    a3, page_pixels
    movi    a4, pixels
    movi    a5, pixels + CELLS * 8
    movi    a2, 265
    movi    a8, ui_palette
    movi    a9, 14
1:  l8ui    a6, a3, 0
    bgeu    a6, a9, .Lreturn
    addx4   a6, a6, a8
    l32i    a6, a6, 0
    l32i    a7, a4, 0
    bne     a6, a7, .Lreturn
    addi    a3, a3, 1
    addi    a4, a4, 4
    bltu    a4, a5, 1b

    /* Visiting the same row with a changed value must repaint it. */
    put MATERIAL, 1
    call0   render_submit
    call0   render_wait
    expect PAGE_PALETTE, ui_palette, 266
    call0   present
    put MATERIAL, 0
    present_frame
    /* Tap once past Life to select Digital Rain, then preview it. */
    movi    a13, 6
.Lnext_menu:
    event 2
    addi    a13, a13, -1
    bnez    a13, .Lnext_menu
    expect CURSOR, 6, 273
    put SAVER_ID, 6
    event 1
    expect SAVER_ID, 0, 274
    present_frame
    event 2
    event 2
    expect CURSOR, 8, 158
    event 1
    expect SCREEN, 4, 159
    expect PREVIEW, 1, 275
    expect SAVER_ID, 0, 276

    /* A new trail may not clear the visible image during a scan. */
    call0   .Lfingerprint
    mov     a14, a2
    call0   render_submit
    call0   render_wait
    expect PAGE_PALETTE, rain_palette, 277
    call0   .Lfingerprint
    beq     a2, a14, 1f
    movi    a2, 278
    j       .Lreturn
1:  call0   present
    expect PAGE_PALETTE, 0, 279
    call0   .Lfingerprint
    bne     a2, a14, 1f
    movi    a2, 280
    j       .Lreturn
1:

    /* Draw through the worker on every frame. Compare two complete
     * images so a blank, stale or frozen saver fails with 206 + its ID.
     * Life advances every eighth frame. The other scenes move sooner. */
    movi    a13, 0
.Lsaver:
    s32i    a13, a12, SAVER_ID
    present_frame
    call0   .Lfingerprint
    mov     a14, a2
    movi    a15, 4
    bnei    a13, 6, .Lanimate
    movi    a15, 8
.Lanimate:
    present_frame
    addi    a15, a15, -1
    bnez    a15, .Lanimate
    call0   .Lfingerprint
    bne     a2, a14, 1f
    movi    a2, 206
    add     a2, a2, a13
    j       .Lreturn
1:  addi    a13, a13, 1
    blti    a13, SAVERS, .Lsaver

    event 1                       /* Leave preview. Open Stats and About. */
    expect SCREEN, 1, 213
    expect PREVIEW, 0, 214
    event 2
    event 1
    expect SCREEN, 2, 215
    put FRAME, -3
    present_frame
    put FRAME, 2
    call0   render_submit
    call0   render_wait
    expect PAGE_PALETTE, 0, 267
    put FRAME, 3
    call0   render_submit
    call0   render_wait
    expect PAGE_PALETTE, ui_palette, 268
    call0   present
    event 1
    event 2
    event 1
    expect SCREEN, 3, 216
    present_frame
    put FRAME, 900
    call0   render_submit
    call0   render_wait
    expect PAGE_PALETTE, 0, 269
    event 1
    event 2
    event 1                       /* Exit applies one pending restart. */
    expect SCREEN, 0, 217
    expect RESTART, 0, 218
    expect HIRES, 1, 219
    put AX, 0
    movi    a2, pixels2 + (MID+50)*640 + 320
    movi    a3, 0xdeadbeef
    s32i    a3, a2, 0
    memw
    present_frame
    expect TOTAL, FINE_GRAINS, 220
    expect UPPER, FINE_GRAINS, 221
    l32i    a14, a12, LAST_TICK
    advance (10000*TICKS_MS)
    expect TIME_MS, 0, 222
    put MATERIAL, (MAT_COUNT - 1)
    event 2
    expect MATERIAL, 0, 223
    event 1
    expect PALETTE, 0, 224
    event 3
    expect PAUSED, 1, 225
    event 3
    expect PAUSED, 0, 226
    movi    a2, pixels2 + (MID+50)*640 + 320
    l32i    a2, a2, 0
    movi    a3, 0xdeadbeef
    bne     a2, a3, 1f
    movi    a2, 227
    j       .Lreturn

    /* A sustained flip in Free Play rotates gravity and leaves the pile
     * untouched. No fine_step has happened since the initial fill. */
1:  put AY, -16384
    movi    a13, 12
.Lfree_turn:
    call0   motion
    addi    a13, a13, -1
    bnez    a13, .Lfree_turn
    expect ORIENT, -COLS, 242
    present_frame
    expect UPPER, FINE_GRAINS, 243

    /* Each material starts with the same full chamber. Give it one
     * impulse and three advancing frames with a vertical gravity vector.
     * Check for any movement and count all grains in the rendered grid. */
    put ORIENT, COLS
    put HUD_FLIP, 0
    put FLAT, 0
    put LEAN, 0
    put AY, 16384
    movi    a13, 0
.Lmaterial:
    s32i    a13, a12, MATERIAL
    call0   new_run
    put FRAME, 42
    put SHAKE, 1
    movi    a14, 0
    movi    a15, 3
.Lfree_step:
    call0   fine_step
    or      a14, a14, a2
    l32i    a2, a12, FRAME
    addi    a2, a2, 1
    s32i    a2, a12, FRAME
    put SHAKE, 0
    addi    a15, a15, -1
    bnez    a15, .Lfree_step
    bnez    a14, 1f
    movi    a2, 228               /* 228..234 no movement */
    j       .Lmaterial_error
1:  present_frame
    expect TOTAL, FINE_GRAINS, 235, .Lmaterial_error
    addi    a13, a13, 1
    blti    a13, MAT_COUNT, .Lmaterial
    require_word core_status, 1, 244
    require_word psram_status, 1, 245

    /* Regression for PSRAM starvation of LCD DMA. Every quartet must
     * reference the two internal planes, even at the last scan line. */
    movi    a3, lcd_descriptors
    movi    a4, pixels
    movi    a5, pixels2
    movi    a6, ROWS
    movi    a7, 640
    movi    a2, 246
1:  l32i    a8, a3, 4
    bne     a8, a4, .Lreturn
    l32i    a8, a3, 16
    bne     a8, a4, .Lreturn
    l32i    a8, a3, 28
    bne     a8, a5, .Lreturn
    l32i    a8, a3, 40
    bne     a8, a5, .Lreturn
    add     a4, a4, a7
    add     a5, a5, a7
    addi    a3, a3, 48
    addi    a6, a6, -1
    bnez    a6, 1b

    /* Inject inactivity and a wake movement without waiting 30 seconds. */
    put ACTIVITY, 0
    put AUTO_DIM, 1
    put TIMEOUT, 2
    put IDLE_MS, 12000
    call0   ticks
    s32i    a2, a12, LAST_IDLE
    call0   controls
    expect DIMMED, 1, 247
    expect SCREEN, 0, 248
    put IDLE_MS, 30000
    call0   controls
    expect SCREEN, 4, 249
    present_frame
    require_word lcd_descriptors+28, pixels, 250
    put ACTIVITY, 1
    call0   controls
    expect SCREEN, 0, 251
    expect DIMMED, 0, 252
    present_frame
    expect TOTAL, FINE_GRAINS, 253

    /* Force the fallback and check that reusing plane two as a lattice
     * still works. Return to Timer before restoring the capability bit. */
    put SCREEN, 1
    present_frame
    movi    a3, psram_status
    movi    a4, 0
    s32i    a4, a3, 0
    put SCREEN, 0
    call0   new_run
    call0   fine_step
    present_frame
    expect TOTAL, FINE_GRAINS, 254
    /* With PSRAM disabled every byte of the fine lattice is in plane 2.
     * Visiting Settings must leave those particles in place. */
    put SCREEN, 1
    present_frame
    put SCREEN, 0
    present_frame
    expect TOTAL, FINE_GRAINS, 270
    require_word page_timeouts, 0, 271
    movi    a3, page_ticks
    l32i    a3, a3, 0
    movi    a2, 272
    beqz    a3, .Lreturn
    movi    a4, 10*TICKS_MS
    bgeu    a3, a4, .Lreturn
    put MODE, 0
    call0   new_run
    movi    a3, psram_status
    movi    a4, 1
    s32i    a4, a3, 0
    put ACTIVITY, 0
    put IDLE_MS, 300000
    call0   controls
    expect SCREEN, 0, 255
    movi    a2, 0
    j       .Lreturn
.Lmaterial_error:
    add     a2, a2, a13           /* 235..241 lost or duplicated grains */
.Lreturn:
    l32i    a15, a1, 16
    l32i    a14, a1, 12
    l32i    a13, a1, 8
    l32i    a12, a1, 4
    l32i    a0, a1, 0
    addi    a1, a1, 32
    ret
.size run_checks, . - run_checks


/* A position-sensitive rolling checksum over every RGB565 pair. */
.balign 4
.Lfingerprint:
    movi    a2, 0x811c9dc5
    movi    a3, pixels
    movi    a4, pixels + CELLS * 8
    movi    a5, 0x01000193
1:  l32i    a6, a3, 0
    xor     a2, a2, a6
    mull    a2, a2, a5
    addi    a3, a3, 4
    bltu    a3, a4, 1b
    ret
