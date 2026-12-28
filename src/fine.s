/* Free Play. 160 x 410 fine cells in CPU-addressable memory. Air is 0 and
 * glass is 128. Grains pack vx+4, vy+4 (3 bits apiece), a shade bit
 * and a sweep tag. One tag toggle per step keeps a deflected grain from
 * being integrated twice, including after a pause or a menu visit. */
.include "layout.inc"
.section .text
.global fine_init, fine_step, fine_draw
.balign 4
fine_init:
    movi    a2, cells
    movi    a3, speeds
    movi    a4, psram_status
    l32i    a4, a4, 0
    beqz    a4, 2f
    /* Preserve the glass outline and highlights before the second
     * internal plane starts receiving live pixels. */
    movi    a3, EXT_GLASS
    movi    a4, CELLS * 2 / 4
1:  l32i    a5, a2, 0
    s32i    a5, a3, 0
    addi    a3, a3, 4
    addi    a2, a2, 4
    addi    a4, a4, -1
    bnez    a4, 1b
    movi    a2, EXT_GLASS
    movi    a3, EXT_GRID
2:  movi    a4, state
    s32i    a2, a4, BACKDROP
    s32i    a3, a4, GRID
    movi    a4, ROWS
    movi    a9, 0
1:  movi    a5, COLS
2:  l8ui    a6, a2, 0
    movi    a7, 0x8080
    bgeui   a6, 10, 3f
    movi    a7, 0
    beqz    a6, 3f
    movi    a7, 0x2464
    bbci    a6, 0, 4f
    movi    a7, 0x6424
4:  s8i     a9, a2, 0
3:  s16i    a7, a3, 0
    s16i    a7, a3, FINE_WIDTH
    addi    a2, a2, 1
    addi    a3, a3, 2
    addi    a5, a5, -1
    bnez    a5, 2b
    movi    a5, FINE_WIDTH
    add     a3, a3, a5
    addi    a4, a4, -1
    bnez    a4, 1b
    movi    a2, state
    s32i    a9, a2, EPOCH
    movi    a3, -1
    s32i    a3, a2, OLD_MAT
    ret

/* a2 current cell, a3 destination, a4 particle, a5/a6 velocity,
 * a7..a10 scratch, a11 stride, a12 stop, a13 material, a14 tag,
 * a15 displacement count. Keep positions and velocity in one byte grid. */
.equ GX,     16
.equ GY,     20
.equ DOWN,   24
.equ ACROSS, 28
.equ RANDOM, 32
.equ KICK,   36
.equ CAP,    40
.balign 4
fine_step:
    addi    a1, a1, -48
    s32i    a12, a1, 0
    s32i    a13, a1, 4
    s32i    a14, a1, 8
    s32i    a15, a1, 12
    movi    a15, 0
    movi    a2, state
    l32i    a13, a2, MATERIAL
    l32i    a3, a2, SHAKE
    beqz    a3, 1f
    addi    a4, a3, -1
    s32i    a4, a2, SHAKE
1:  l32i    a4, a2, OLD_MAT
    s32i    a13, a2, OLD_MAT
    bnei    a13, 5, 1f
    beq     a13, a4, 1f
    movi    a3, 1               /* initial drift in zero gravity */
1:  s32i    a3, a1, KICK
    l32i    a4, a2, FRAME
    movi    a5, 0x9e3779b9
    mull    a4, a4, a5
    addi    a4, a4, 1
    s32i    a4, a1, RANDOM
    movi    a10, 3
    beqi    a13, 2, .Lthick
    bnei    a13, 6, 1f
.Lthick:
    /* Half rate and a lower terminal velocity for viscous oil / snow. */
    movi    a10, 1
    bnez    a3, 1f
    bbsi    a4, 0, .Lreturn
1:  s32i    a10, a1, CAP
    l32i    a14, a2, EPOCH
    movi    a4, 128
    xor     a14, a14, a4
    s32i    a14, a2, EPOCH
    l32i    a3, a2, FLOW
    l32i    a4, a2, LEAN
    abs     a5, a3
    srai    a6, a3, 31
    movi    a7, 1
    or      a6, a6, a7
    movi    a7, FINE_WIDTH
    beqi    a5, 1, .Lside
    mov     a8, a4
    mov     a9, a6
    add     a3, a3, a3
    movi    a7, 1
    j       .Laxes
.Lside:
    mov     a8, a6
    mov     a9, a4
.Laxes:
    s32i    a3, a1, DOWN
    s32i    a7, a1, ACROSS
    l32i    a5, a2, FLAT
    bnez    a5, .Lbalance
    bnei    a13, 5, 1f
.Lbalance:
    movi    a8, 0
    movi    a9, 0
    s32i    a8, a1, DOWN
1:  s32i    a8, a1, GX
    s32i    a9, a1, GY
    l32i    a2, a2, GRID
    movi    a12, FINE_SIZE
    add     a12, a12, a2
    movi    a11, 1
    bltz    a3, .Lcell
    addi    a4, a2, -1
    addi    a2, a12, -1
    mov     a12, a4
    movi    a11, -1
.Lcell:
    l8ui    a4, a2, 0
    beqz    a4, .Lnext
    beqi    a4, 128, .Lnext
    xor     a7, a4, a14
    bbci    a7, 7, .Lnext
    extui   a5, a4, 0, 3
    extui   a6, a4, 3, 3
    addi    a5, a5, -4
    addi    a6, a6, -4
    l32i    a7, a1, KICK
    beqz    a7, .Lgravity
    l32i    a8, a1, RANDOM
    movi    a9, 1664525
    mull    a8, a9, a8
    movi    a9, 1013904223
    add     a8, a8, a9
    s32i    a8, a1, RANDOM
    extui   a5, a8, 16, 3
    extui   a6, a8, 24, 3
    addi    a5, a5, -3
    addi    a6, a6, -3
    j       .Llimit
.Lgravity:
    l32i    a7, a1, GX
    l32i    a8, a1, GY
    bnei    a13, 6, 1f
    /* Crosswind varies in time and space. */
    l32i    a9, a1, RANDOM
    xor     a9, a9, a2
    extui   a9, a9, 4, 2
    movi    a10, 1
    min     a9, a9, a10
    beqz    a9, 2f
    bbsi    a2, 1, 2f
    neg     a9, a9
2:  add     a7, a7, a9
1:  add     a5, a5, a7
    add     a6, a6, a8
.Llimit:
    l32i    a7, a1, CAP
    neg     a8, a7
    min     a5, a5, a7
    max     a5, a5, a8
    min     a6, a6, a7
    max     a6, a6, a8
    mov     a3, a2
    /* Trace one cell at a time to avoid tunneling at the waist. */
    abs     a7, a5
    beqz    a7, .Ly
    srai    a8, a5, 31
    movi    a9, 1
    or      a8, a8, a9
1:  add     a9, a3, a8
    l8ui    a10, a9, 0
    bnez    a10, .Lhitx
    mov     a3, a9
    addi    a7, a7, -1
    bnez    a7, 1b
    j       .Ly
.Lhitx:
    neg     a5, a5
    beqi    a13, 5, .Ly
    bnei    a13, 4, 1f
    add     a5, a5, a8
    j       .Ly
1:  movi    a5, 0
.Ly:
    abs     a7, a6
    beqz    a7, .Lblocked
    movi    a8, FINE_WIDTH
    bgez    a6, 1f
    neg     a8, a8
1:  add     a9, a3, a8
    l8ui    a10, a9, 0
    bnez    a10, .Lhity
    mov     a3, a9
    addi    a7, a7, -1
    bnez    a7, 1b
    j       .Lcommit
.Lhity:
    neg     a6, a6
    beqi    a13, 5, .Lcommit
    bnei    a13, 4, 1f
    srai    a8, a8, 31
    movi    a9, 1
    or      a8, a8, a9
    add     a6, a6, a8
    j       .Lcommit
1:  movi    a6, 0
.Lblocked:
    bne     a3, a2, .Lcommit
    beqi    a13, 5, .Lcommit
    l32i    a7, a1, DOWN
    beqz    a7, .Lcommit
    /* Try both downhill diagonals. Granular materials stop on a slope
     * sooner than liquids. Liquids also equalize sideways. */
    l32i    a8, a1, ACROSS
    l32i    a9, a1, RANDOM
    add     a9, a9, a2
    bbci    a9, 0, 1f
    neg     a8, a8
1:  bnei    a13, 6, 1f
    bbsi    a9, 1, .Lcommit
1:  bnei    a13, 0, 1f
    bbsi    a9, 2, .Lcommit
1:  add     a9, a2, a7
    add     a7, a9, a8
    l8ui    a10, a7, 0
    beqz    a10, .Lroll
    sub     a7, a9, a8
    l8ui    a10, a7, 0
    beqz    a10, .Lroll
    addi    a9, a13, -1
    bgeui   a9, 3, .Lcommit
    /* Mercury beads resist separation at a free surface. */
    bnei    a13, 3, 1f
    l32i    a10, a1, DOWN
    sub     a10, a2, a10
    l8ui    a10, a10, 0
    beqz    a10, .Lcommit
1:  add     a7, a2, a8
    l8ui    a10, a7, 0
    beqz    a10, .Lspread
    neg     a8, a8
    add     a7, a2, a8
    l8ui    a10, a7, 0
    bnez    a10, .Lcommit
.Lspread:
    beqi    a13, 2, .Lroll
    add     a9, a7, a8
    l8ui    a10, a9, 0
    movnez  a9, a7, a10
    mov     a7, a9
.Lroll:
    mov     a3, a7
.Lcommit:
    beq     a2, a3, 1f
    movi    a7, 0
    s8i     a7, a2, 0
    addi    a15, a15, 1
1:  addi    a5, a5, 4
    addi    a6, a6, 4
    addx8   a5, a6, a5
    movi    a6, 64
    and     a4, a4, a6
    or      a5, a5, a4
    or      a5, a5, a14
    s8i     a5, a3, 0
.Lnext:
    add     a2, a2, a11
    bne     a2, a12, .Lcell
.Lreturn:
    mov     a2, a15
    l32i    a12, a1, 0
    l32i    a13, a1, 4
    l32i    a14, a1, 8
    l32i    a15, a1, 12
    addi    a1, a1, 48
    ret

/* One word per pair of adjacent LCD pixels. The even and odd subrows
 * share the same shaded background until overdrawn. Count live grains
 * while compositing, independent of which ones moved this frame. */
.balign 4
fine_draw:
    addi    a1, a1, -32
    s32i    a0, a1, 16
    s32i    a12, a1, 0
    s32i    a13, a1, 4
    s32i    a14, a1, 8
    s32i    a15, a1, 12
    movi    a3, state
    l32i    a4, a3, CANVAS
    l32i    a6, a3, BACKDROP
    l32i    a3, a3, GRID
    movi    a5, CELLS
    add     a6, a6, a5
    movi    a5, pixels2
    movi    a0, pixels
    movi    a7, 0
    movi    a12, ROWS
    movi    a13, psram_status
    l32i    a13, a13, 0
    movi    a14, 0
.Lrow:
    movi    a15, FINE_WIDTH
.Lpair:
    l32i    a8, a4, 0
    mov     a9, a8
    .macro composite offset, dst
        l8ui    a10, a3, \offset
        extui   a10, a10, 0, 7
        beqz    a10, 1f
        addi    a7, a7, 1
        /* Stable shade + subtle facets within each lighting band. */
        extui   a11, a10, 6, 1
        slli    a11, a11, 2
        movi    a10, 0x9e3779b9
        mull    a10, a3, a10
        .if \offset
            srli    a10, a10, 4
            extui   a10, a10, 25, 2
        .else
            extui   a10, a10, 30, 2
        .endif
        xor     a11, a11, a10
        l8ui    a10, a6, 0
        add     a10, a10, a11
        addx8   a10, a10, a2
        l32i    \dst, a10, 8
    1:
    .endm
    composite 0, a8
    composite FINE_WIDTH, a9
    beqz    a13, .Lmerge
    s32i    a9, a5, 0
    j       .Leven
.Lmerge:
    /* Without mapped PSRAM, show both subrows on one repeated line. */
    l8ui    a10, a3, FINE_WIDTH
    extui   a10, a10, 0, 7
    movnez  a8, a9, a10
.Leven:
    s32i    a8, a0, 0
    addi    a0, a0, 4
    addi    a4, a4, 4
    addi    a5, a5, 4
    addi    a3, a3, 1
    bbci    a15, 0, 1f
    addi    a6, a6, 1
1:  addi    a15, a15, -1
    bnez    a15, .Lpair
    movi    a10, FINE_WIDTH
    add     a3, a3, a10
    addi    a12, a12, -1
    movi    a10, ROWS - MID
    bne     a12, a10, 1f
    mov     a14, a7
1:  bnez    a12, .Lrow
    movi    a2, state
    s32i    a7, a2, TOTAL
    s32i    a14, a2, UPPER
    l32i    a12, a1, 0
    l32i    a13, a1, 4
    l32i    a14, a1, 8
    l32i    a15, a1, 12
    l32i    a0, a1, 16
    addi    a1, a1, 32
    ret
