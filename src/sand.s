/* Integer sand physics. Sweep from the floor towards the ceiling so a
 * grain can move at most once per tick. Swapping the two strides makes
 * the same loop work in all four orientations, with no second grid. */
.include "layout.inc"

.section .text
.global sand_step
.balign 4
/* a2 = downhill offset (+/-COLS, +/-1)
 * a3 = bias toward lower (-1) or higher (+1) transverse coordinates, or 0
 * Returns the number of moved grains in a2. */
sand_step:
    addi    a1, a1, -16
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
    /* Meter both vertical directions at the narrowest row. A staggered
     * stream leaves visible gaps between grains in the lower chamber. */
    movi    a10, MID - 1
    bne     a6, a10, .Lcell
    movi    a10, state
    l32i    a10, a10, FRAME
    extui   a10, a10, 0, 3
    movi    a9, 0x4d
    ssr     a10
    srl     a9, a9
    bbsi    a9, 0, .Lcell
    mull    a9, a4, a13             /* Cross the metered row without moving sand. */
    add     a5, a5, a9
    j       .Lnext_line
.Lcell:
    l8ui    a8, a5, 0
    addi    a9, a8, -1
    bgeui   a9, LAST_GRAIN, .Lskip
    add     a9, a5, a2
    beqz    a3, .Lstraight
    /* A tilted board favours the downhill diagonal. */
    add     a9, a9, a15
    l8ui    a10, a9, 0
    beqz    a10, .Lmove
    sub     a9, a9, a15
.Lstraight:
    l8ui    a10, a9, 0
    beqz    a10, .Lmove
    bnez    a3, .Lskip
    add     a9, a9, a15
    l8ui    a10, a9, 0
    beqz    a10, .Lmove
    sub     a9, a5, a15
    add     a9, a9, a2
    l8ui    a10, a9, 0
    bnez    a10, .Lskip
.Lmove:
    s8i     a8, a9, 0
    s8i     a11, a5, 0
    addi    a14, a14, 1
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
    addi    a1, a1, 16
    ret
