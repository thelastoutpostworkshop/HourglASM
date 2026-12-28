/* Gravity-aligned sweeps propagate a hole uphill. Every moving grain
 * lands in a row already visited. A byte per cell carries its speed
 * (0..4) or a single-frame impact marker for the renderer. */
.include "layout.inc"
.section .bss
.balign 4
.global speeds
speeds: .space CELLS
.section .rodata
.Lfriction: .byte 1, 0, 3, 1, 0, 3  /* theme-specific resistance to sliding */
.section .text
.global sand_step
.balign 4
/* a2 is downhill (+/-COLS or +/-1), a3 transverse bias (-1,0,+1).
 * Return the count moved. The solid outer ring bounds every probe. */
sand_step:
    addi    a1, a1, -32
    s32i    a12, a1, 0
    s32i    a0, a1, 16
    movi    a12, speeds
    movi    a9, cells
    sub     a12, a12, a9
    movi    a9, state
    l32i    a10, a9, PALETTE
    movi    a11, .Lfriction
    add     a10, a10, a11
    l8ui    a10, a10, 0
    s32i    a10, a1, 20
    l32i    a10, a9, FRAME
    s32i    a10, a1, 24
    s32i    a13, a1, 4
    s32i    a14, a1, 8
    s32i    a15, a1, 12
    movi    a14, 0
    movi    a5, cells + COLS + 1
    abs     a4, a2
    beqi    a4, 1, .Lside
    movi    a4, 1
    movi    a6, ROWS - 2
    movi    a13, COLS - 2
    bltz    a2, .Lbias
    movi    a5, cells + (ROWS - 2) * COLS + 1
    j       .Lbias
.Lside:
    movi    a4, COLS
    movi    a6, COLS - 2
    movi    a13, ROWS - 2
    bltz    a2, .Lbias
    movi    a5, cells + 2 * COLS - 2
.Lbias:
    movi    a11, 0
    mov     a15, a4
    bltz    a3, .Lnegative
    bnez    a3, .Lline
    movi    a10, state
    l32i    a10, a10, FRAME
    bbci    a10, 0, .Lline
.Lnegative:
    neg     a15, a15

.Lline:
    mov     a7, a13
.Lcell:
    l8ui    a8, a5, 0
    addi    a9, a8, -1
    bgeui   a9, LAST_GRAIN, .Lskip
    add     a9, a5, a2
    beqz    a3, .Lstraight
    add     a9, a9, a15
    l8ui    a10, a9, 0
    beqz    a10, .Lmove
    sub     a9, a9, a15
.Lstraight:
    l8ui    a10, a9, 0
    beqz    a10, .Lmove
    bnez    a3, .Lrest
    /* Static grains roll off unsupported slopes. Stagger the start of
     * a slide by grain and position instead of shifting a whole layer. */
    l32i    a10, a1, 24
    add     a10, a10, a5
    add     a10, a10, a8
    l32i    a11, a1, 20
    and     a10, a10, a11
    bnez    a10, .Lrest
    add     a9, a9, a15
    l8ui    a10, a9, 0
    beqz    a10, .Lmove
    sub     a9, a5, a15
    add     a9, a9, a2
    l8ui    a10, a9, 0
    bnez    a10, .Lrest
.Lmove:
    movi    a11, 1
    abs     a10, a2
    beqi    a10, 1, .Lfree
    /* a6 counts down from the floor. For either orientation the floor
     * has the largest index and the center row has index MID. */
    movi    a10, MID - 1
    blt     a10, a6, .Lfree
    /* On the source side, stay one row per step to respect the gate. */
    bne     a6, a10, .Lcommit
    movi    a10, state
    l32i    a0, a10, RELEASED
    l32i    a11, a10, TARGET
    bgeu    a0, a11, .Lrest
    addi    a0, a0, 1
    s32i    a0, a10, RELEASED
    movi    a11, 1
    j       .Lcommit
.Lfree:
    /* A nearly horizontal slant must not advance the timer by allowing
     * diagonal movement through the neck from the side. */
    abs     a10, a2
    bnei    a10, 1, .Laccelerate
    movi    a10, cells + MID * COLS
    sub     a10, a9, a10
    movi    a0, COLS
    bltu    a10, a0, .Lrest
    movi    a10, cells + MID * COLS
    sub     a10, a5, a10
    bltu    a10, a0, .Lrest
.Laccelerate:
    add     a10, a5, a12
    l8ui    a11, a10, 0
    extui   a11, a11, 0, 3
    addi    a11, a11, 1
    movi    a10, 4
    min     a11, a11, a10
    mov     a0, a11
.Lflight:
    addi    a0, a0, -1
    beqz    a0, .Lcommit
    add     a10, a9, a2
    l8ui    a10, a10, 0
    bnez    a10, .Limpact
    add     a9, a9, a2
    j       .Lflight
.Limpact:
    movi    a11, 0x80
.Lcommit:
    s8i     a8, a9, 0
    add     a9, a9, a12
    s8i     a11, a9, 0
    movi    a11, 0
    s8i     a11, a5, 0
    add     a10, a5, a12
    s8i     a11, a10, 0
    addi    a14, a14, 1
    j       .Lskip
.Lrest:
    add     a10, a5, a12
    l8ui    a11, a10, 0
    extui   a11, a11, 0, 3
    movi    a0, 0
    blti    a11, 3, 1f
    movi    a0, 0x80
1:  s8i     a0, a10, 0
.Lskip:
    add     a5, a5, a4
    addi    a7, a7, -1
    bnez    a7, .Lcell
.Lnext_line:
    /* Re-enter on the same edge and scan the next line in reverse.
     * A fixed scan direction always drains one side of the glass first. */
    sub     a5, a5, a4
    sub     a5, a5, a2
    neg     a4, a4
    bnez    a3, 1f
    neg     a15, a15               /* Alternate tie-breaking across rows. */
1:  addi    a6, a6, -1
    bnez    a6, .Lline
    mov     a2, a14
    l32i    a13, a1, 4
    l32i    a14, a1, 8
    l32i    a15, a1, 12
    l32i    a12, a1, 0
    l32i    a0, a1, 16
    addi    a1, a1, 32
    ret

/* Kick grains in eight directions. Every traced path stops at the
 * frame and the midpoint, preserving the timer's grain accounting. */
.section .rodata
.Lvectors: .byte -81, -80, -79, -1, 1, 79, 80, 81
.section .text
.global scatter
.balign 4
scatter:
    movi    a2, state
    l32i    a2, a2, FRAME
    movi    a3, 0x9e3779b9
    add     a2, a2, a3
    movi    a3, 1700
    movi    a4, cells
    movi    a5, cells + MID * COLS
.Lattempt:
    movi    a6, 1664525
    mull    a2, a2, a6
    movi    a6, 1013904223
    add     a2, a2, a6
    extui   a6, a2, 16, 16
    movi    a7, CELLS
    mull    a6, a6, a7
    extui   a6, a6, 16, 16
    add     a6, a6, a4
    l8ui    a7, a6, 0
    addi    a8, a7, -1
    bgeui   a8, LAST_GRAIN, .Lagain
    sub     a8, a6, a5
    movi    a9, COLS
    bltu    a8, a9, .Lagain
    extui   a8, a2, 8, 3
    movi    a9, .Lvectors
    add     a8, a8, a9
    l8ui    a8, a8, 0
    sext    a8, a8, 7
    extui   a9, a2, 12, 4
    addi    a9, a9, 4
    mov     a10, a6
.Ltrace:
    add     a10, a10, a8
    sub     a11, a10, a5
    movi    a7, COLS
    bltu    a11, a7, .Lagain
    l8ui    a11, a10, 0
    addi    a7, a11, -1
    bltui   a7, LAST_GRAIN, 1f
    bnez    a11, .Lagain
1:  addi    a9, a9, -1
    bnez    a9, .Ltrace
    bnez    a11, .Lagain
    l8ui    a7, a6, 0
    s8i     a7, a10, 0
    s8i     a11, a6, 0
    movi    a9, speeds
    sub     a9, a9, a4
    add     a6, a6, a9
    s8i     a11, a6, 0
    add     a10, a10, a9
    movi    a11, 2
    s8i     a11, a10, 0
.Lagain:
    addi    a3, a3, -1
    bnez    a3, .Lattempt
    ret
