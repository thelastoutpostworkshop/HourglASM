/* QMI8658 samples are signed, 16384 counts/g. Use the raw difference for
 * shaking, but filter gravity so hand tremor doesn't reverse a timer. */
.include "layout.inc"
.section .bss
.balign 4
.Lmotion: .space 40
.equ FX, 12
.equ FY, 16
.equ REVERSE, 20
.equ WINDOW, 24
.equ LOCKOUT, 28
.equ PHASE, 32
.equ SEEN, 36

.section .text
.global motion
.balign 4
motion:
    movi    a8, state
    movi    a9, .Lmotion
    l32i    a2, a8, AX
    l32i    a3, a8, AY
    l32i    a4, a8, AZ
    or      a5, a2, a3
    or      a5, a5, a4
    beqz    a5, .Lflat
    movi    a5, 0
    .macro jerk axis, offset
        l32i    a6, a9, \offset
        s32i    \axis, a9, \offset
        sub     a6, a6, \axis
        abs     a6, a6
        max     a5, a5, a6
    .endm
    jerk    a2, 0
    jerk    a3, 4
    jerk    a4, 8
    l32i    a6, a9, SEEN
    bnez    a6, .Ldetect
    movi    a6, 1
    s32i    a6, a9, SEEN
    s32i    a2, a9, FX
    s32i    a3, a9, FY
    j       .Lgravity
.Ldetect:
    /* Two impulses inside ~280 ms, with a cooldown between bursts. */
    l32i    a6, a9, LOCKOUT
    beqz    a6, 1f
    addi    a6, a6, -1
    s32i    a6, a9, LOCKOUT
    j       .Lgravity
1:  l32i    a6, a9, WINDOW
    movi    a7, 11200
    bltu    a5, a7, .Ldecay
    bnez    a6, .Lkick
    movi    a6, 13
    s32i    a6, a9, WINDOW
    j       .Lgravity
.Lkick:
    movi    a6, 0
    s32i    a6, a9, WINDOW
    movi    a6, 36
    s32i    a6, a9, LOCKOUT
    movi    a6, 7
    s32i    a6, a8, SHAKE
    l32i    a6, a8, SHAKES
    addi    a6, a6, 1
    s32i    a6, a8, SHAKES
    j       .Lgravity
.Ldecay:
    beqz    a6, .Lgravity
    addi    a6, a6, -1
    s32i    a6, a9, WINDOW
.Lgravity:
    .macro smooth reg, offset
        l32i    a6, a9, \offset
        sub     \reg, \reg, a6
        srai    \reg, \reg, 2
        add     \reg, \reg, a6
        s32i    \reg, a9, \offset
    .endm
    smooth  a2, FX
    smooth  a3, FY
    abs     a4, a2
    abs     a5, a3
    max     a6, a4, a5
    movi    a7, 6554
    l32i    a10, a8, FLAT
    bnez    a10, 1f
    movi    a7, 5300
1:  l32i    a11, a8, MODE
    beqz    a11, 2f
    srli    a7, a7, 2            /* Free Play responds to small inclines. */
2:  blt     a6, a7, .Lflat
    movi    a10, 0
    s32i    a10, a8, FLAT
    blt     a5, a4, .Lhorizontal
    /* Only commit to the opposite vertical direction after it persists.
     * Brief motion near the horizontal never empties and refills the glass. */
    l32i    a11, a8, ORIENT
    xor     a7, a11, a3
    bgez    a7, .Lvertical
    l32i    a7, a9, REVERSE
    addi    a7, a7, 1
    s32i    a7, a9, REVERSE
    blti    a7, 6, .Lpending
    neg     a11, a11
    s32i    a11, a8, ORIENT
    s32i    a10, a9, REVERSE
    s32i    a10, a8, LEAN
    extui   a7, a3, 31, 1
    s32i    a7, a8, HUD_FLIP
    l32i    a7, a8, MODE
    bnez    a7, .Lvertical
    j       new_run
.Lvertical:
    s32i    a10, a9, REVERSE
    extui   a7, a3, 31, 1
    s32i    a7, a8, HUD_FLIP
.Lpending:
    s32i    a11, a8, FLOW
    mov     a3, a2
    j       .Llean
.Lhorizontal:
    s32i    a10, a9, REVERSE
    srai    a2, a2, 31
    movi    a7, 1
    or      a2, a2, a7
    s32i    a2, a8, FLOW
.Llean:
    /* Accumulate the minor axis, taking a diagonal step on overflow.
     * Even a small tilt produces a proportional drift without floats. */
    l32i    a7, a9, PHASE
    abs     a4, a3
    movi    a5, 750
    blt     a4, a5, .Lstraight
    add     a7, a7, a4
    blt     a7, a6, .Lstraight
    sub     a7, a7, a6
    srai    a10, a3, 31
    movi    a5, 1
    or      a10, a10, a5
.Lstraight:
    s32i    a7, a9, PHASE
    s32i    a10, a8, LEAN
    ret
.Lflat:
    movi    a7, 1
    s32i    a7, a8, FLAT
    movi    a7, 0
    s32i    a7, a9, REVERSE
    s32i    a7, a8, LEAN
    l32i    a7, a8, ORIENT
    s32i    a7, a8, FLOW
    ret
