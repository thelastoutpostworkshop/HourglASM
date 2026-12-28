/* Atmospheric layers and completion fireworks. Read-only against the
 * physics arrays. Only draw over air and sky, apart from the narrowly
 * clipped panel details and lava refraction below. */
.include "layout.inc"

.section .bss
.balign 4
.Lfinish_clock: .space 4

.section .rodata
.balign 4
/* Low-energy specks through the brightest highlights, in theme order. */
.Link:
    .short 0x51e5,0x9363,0xe4c5,0xff30,0x72c7,0x9370,0xfee8,0xffda
    .short 0x5bd3,0x8597,0x877d,0xdfff,0x2d38,0x6efc,0xb7ff,0xffff
    .short 0x9803,0xc8c1,0xfaa0,0xff80,0x9011,0xfa63,0xff28,0xffdd
    .short 0x702e,0xa318,0xfd3e,0x47ff,0x3274,0xc99c,0x56ff,0xfb9f
    .short 0x42d2,0x841e,0xeb7f,0xe7ff,0x8bfb,0xe458,0xb71f,0xffdb
    .short 0x1349,0x24ce,0x5f88,0xe7fa,0x25e3,0x8ef7,0xcfe3,0xfffb

.section .text
.macro osc dst,src
    extui   \dst, \src, 0, 8
    add     \dst, \dst, a13
    l8ui    \dst, \dst, 0
    sext    \dst, \dst, 7
.endm
.macro random_point
    movi    a6, 1664525
    mull    a11, a11, a6
    movi    a6, 1013904223
    add     a11, a11, a6
.endm

.global effects_draw
.balign 4
effects_draw:
    addi    a1, a1, -48
    s32i    a0, a1, 0
    s32i    a12, a1, 4
    s32i    a13, a1, 8
    s32i    a14, a1, 12
    s32i    a15, a1, 16
    s32i    a5, a1, 20
    movi    a2, state
    l32i    a12, a2, FRAME
    movi    a13, wave_q7
    l32i    a14, a2, CANVAS
    l32i    a15, a2, BACKDROP
    l32i    a9, a2, PALETTE
    movi    a4, .Link
    slli    a5, a9, 4
    add     a4, a4, a5
    s32i    a4, a1, 24
    s32i    a9, a1, 28
    beqi    a9, 1, .Lfrost
    beqi    a9, 2, .Lheat
    beqi    a9, 3, .Lscan
    beqi    a9, 4, .Lgalaxy
    beqi    a9, 5, .Lfumes
    /* Amber shafts cross the empty half of the glass. Stagger the
     * particles by depth to keep the sunlight subtle. */
    movi    a10, 92
    movi    a11, 0x3ba6c812
.Lsun:
    random_point
    extui   a3, a11, 24, 8
    srli    a6, a12, 2
    add     a3, a3, a6
    extui   a3, a3, 0, 8
    srli    a2, a3, 2
    extui   a7, a11, 13, 4
    add     a2, a2, a7
    extui   a6, a11, 19, 1
    l32i    a4, a1, 24
    addx2   a4, a6, a4
    l16ui   a4, a4, 0
    movi    a5, 0
    call0   .Ldot
    addi    a10, a10, -1
    bnez    a10, .Lsun
    j       .Lparticles

/* Grow a frost fringe along the existing curved inner edge. Alternate
 * facets catch the light. No water or ice enters the simulation. */
.Lfrost:
    movi    a3, 14
    srli    a10, a12, 2
    osc     a10,a10
    addi    a10, a10, 127
    srli    a10, a10, 2
.Lice:
    addi    a2, a3, -MID
    abs     a2, a2
    addi    a6, a2, -45
    bltz    a6, .Lice_next
    movi    a7, 77
    bge     a2, a7, .Lice_next
    movi    a6, 29
    mull    a6, a6, a3
    extui   a6, a6, 0, 6
    blt     a10, a6, .Lice_next
    extui   a5, a6, 4, 1
    extui   a6, a6, 2, 1
    addi    a2, a6, 6
    movi    a4, 0x6dd9
    call0   .Ldot
    movi    a2, 73
    extui   a6, a3, 1, 1
    sub     a2, a2, a6
    call0   .Ldot
.Lice_next:
    addi    a3, a3, 1
    movi    a2, 191
    blt     a3, a2, .Lice
    j       .Lparticles

/* Volcanic refraction. Shift a few samples by half a cell at the
 * lava/air boundary and draw isolated hot bubbles on this moving edge. */
.Lheat:
    movi    a11, 0x61c885fd
    movi    a10, 480
.Ldistort:
    random_point
    extui   a2, a11, 18, 14
    add     a3, a15, a2
    l8ui    a4, a3, 0
    addi    a4, a4, -1
    bgeui   a4, 8, .Lheat_next
    addx8   a4, a2, a14
    add     a5, a12, a2
    osc     a5,a5
    bltz    a5, .Lheat_next
    addi    a6, a4, -4
    l32i    a6, a6, 0
    s32i    a6, a4, 0
    l8ui    a5, a3, COLS
    addi    a6, a3, -COLS
    l8ui    a6, a6, 0
    mull    a5, a5, a6
    bnez    a5, .Lheat_next
    movi    a6, 0xff92ff92
    s32i    a6, a4, 4
.Lheat_next:
    addi    a10, a10, -1
    bnez    a10, .Ldistort
    j       .Lparticles

/* Two opposing neon sweeps track the rails. Small arcs leap from
 * the rails into the negative space on either side of the throat. */
.Lscan:
    slli    a3, a12, 1
    extui   a3, a3, 0, 8
    movi    a10, 2
.Lsweep:
    addi    a6, a3, -15
    bltz    a6, .Lopposite
    movi    a6, 189
    blt     a6, a3, .Lopposite
    movi    a4, 0x075f
    beqi    a10, 2, 1f
    movi    a4, 0xf8bd
1:  movi    a2, 4
    movi    a5, 0
2:  call0   .Ldot
    addi    a2, a2, 1
    movi    a6, 76
    blt     a2, a6, 2b
.Lopposite:
    movi    a6, 204
    sub     a3, a6, a3
    addi    a10, a10, -1
    bnez    a10, .Lsweep
    extui   a6, a12, 0, 5
    bgei    a6, 5, .Lparticles
    movi    a11, 0x91524
    add     a11, a11, a12
    movi    a10, 22
    movi    a5, 1
    movi    a4, 0xc7ff
.Larc:
    random_point
    extui   a3, a11, 29, 3
    srli    a3, a3, 1
    addi    a3, a3, MID - 2
    addi    a2, a10, 4
    bbci    a12, 5, 1f
    movi    a6, 79
    sub     a2, a6, a2
1:  call0   .Ldot
    addi    a10, a10, -1
    bnez    a10, .Larc
    j       .Lparticles

/* A counter-rotating pair of spiral arms. Stars toward the centre have
 * a shorter orbital period. A diagonal comet sweeps past each cycle. */
.Lgalaxy:
    movi    a10, 76
.Lorbit:
    extui   a9, a10, 1, 6
    addi    a9, a9, 3
    movi    a6, 5
    mull    a2, a9, a6
    add     a2, a2, a12
    bgei    a9, 16, 1f
    add     a2, a2, a12
1:  bbci    a10, 0, 2f
    movi    a6, 128
    add     a2, a2, a6
2:  osc     a3,a2
    addi    a2, a2, 64
    osc     a2,a2
    mull    a2, a2, a9
    mull    a3, a3, a9
    srai    a2, a2, 7
    srai    a3, a3, 8
    addi    a2, a2, 40
    addi    a3, a3, MID
    movi    a4, 0x6af3
    movi    a5, 0
    bbsi    a10, 1, 3f
    movi    a4, 0xad1f
3:  call0   .Ldot
    addi    a10, a10, -1
    bnez    a10, .Lorbit
    movi    a10, 9
.Lcomet:
    extui   a2, a12, 0, 7
    sub     a2, a2, a10
    addi    a3, a2, 23
    movi    a4, 0x841e
    movi    a5, 0
    bnei    a10, 1, 1f
    movi    a4, 0xffff
    movi    a5, 2
1:  call0   .Ldot
    addi    a10, a10, -1
    bnez    a10, .Lcomet
    j       .Lparticles

.Lfumes:
    movi    a10, 148
.Lvapour:
    sub     a3, a10, a12
    extui   a3, a3, 0, 8
    addx2   a2, a3, a12
    osc     a2,a2
    srai    a2, a2, 3
    addi    a2, a2, 40
    movi    a4, 0x140a
    movi    a5, 0
    call0   .Ldot
    addi    a10, a10, -1
    bnez    a10, .Lvapour

/* Deterministic trajectories, evaluated directly from frame and seed.
 * A skip in frame delivery cannot leave stale particles on the glass. */
.Lparticles:
    movi    a10, 140
    movi    a11, 0x8e9b045d
.Lp:
    random_point
    extui   a2, a11, 24, 8
    movi    a6, 72
    mull    a2, a2, a6
    srli    a2, a2, 8
    addi    a2, a2, 4
    extui   a3, a11, 15, 8
    extui   a4, a11, 12, 2
    movi    a5, 0
    extui   a7, a11, 6, 2
    addi    a7, a7, 1
    mull    a7, a7, a12
    srli    a7, a7, 2
    beqz    a9, .Lwind
    beqi    a9, 4, .Lstars
    beqi    a9, 3, .Lbits
    beqi    a9, 1, .Lsnow
    sub     a3, a3, a7
    beqi    a9, 2, .Lember
    extui   a6, a11, 10, 2
    bnez    a6, .Ldrift
    movi    a5, 3
    j       .Ldrift
.Lember:
    extui   a5, a11, 8, 1
    j       .Ldrift
.Lsnow:
    add     a3, a3, a7
    bnei    a4, 3, .Ldrift
    movi    a5, 1
    extui   a6, a11, 9, 2
    bnez    a6, .Ldrift
    movi    a5, 2
.Ldrift:
    add     a6, a7, a11
    osc     a6,a6
    srai    a6, a6, 5
    add     a2, a2, a6
    j       .Lcolour
.Lwind:
    add     a2, a2, a7
    extui   a2, a2, 0, 7
    add     a6, a11, a12
    osc     a6,a6
    srai    a6, a6, 5
    add     a3, a3, a6
    j       .Lcolour
.Lstars:
    srli    a6, a12, 3
    add     a6, a6, a11
    extui   a6, a6, 0, 4
    bnez    a6, .Lcolour
    movi    a5, 2
    movi    a4, 3
    j       .Lcolour
.Lbits:
    add     a3, a3, a7
    extui   a5, a11, 11, 1
.Lcolour:
    extui   a3, a3, 0, 8
    l32i    a6, a1, 24
    addx2   a4, a4, a6
    l16ui   a4, a4, 0
    call0   .Ldot
    addi    a10, a10, -1
    bnez    a10, .Lp

/* Staggered bursts from the throat and both bulbs. The quadratic
 * envelope slows expanding shells while gravity bends their trails. */
    movi    a2, state
    l32i    a3, a2, FINISHED
    movi    a4, .Lfinish_clock
    bnez    a3, .Lburst
    s32i    a3, a4, 0
    j       .Ldone
.Lburst:
    l32i    a12, a4, 0
    addi    a3, a12, 1
    s32i    a3, a4, 0
    l32i    a3, a2, ORIENT
    s32i    a3, a1, 32
    movi    a10, 144
    movi    a11, 0xbe1639dd
.Lsparkle:
    random_point
    mov     a9, a12
    movi    a2, MID
    movi    a6, 96
    bge     a10, a6, 1f
    addi    a9, a9, -32
    addi    a2, a2, -47
    movi    a6, 48
    bge     a10, a6, 1f
    addi    a9, a9, -32
    addi    a2, a2, 94
1:  extui   a9, a9, 0, 7
    movi    a6, 64
    bge     a9, a6, .Lnext_spark
    extui   a6, a11, 21, 3
    addi    a6, a6, 7
    mull    a7, a9, a9
    srli    a7, a7, 7
    sub     a8, a9, a7
    mull    a8, a8, a6
    srli    a8, a8, 3
    l32i    a6, a1, 32
    bgez    a6, 2f
    neg     a7, a7
2:  add     a2, a2, a7
    extui   a6, a11, 24, 8
    osc     a3,a6
    mull    a3, a3, a8
    srai    a3, a3, 7
    add     a3, a3, a2
    addi    a6, a6, 64
    osc     a2,a6
    mull    a2, a2, a8
    srai    a2, a2, 7
    addi    a2, a2, 40
    extui   a4, a11, 17, 2
    addi    a4, a4, 4
    movi    a5, 1
    extui   a6, a11, 12, 3
    bnez    a6, 3f
    movi    a5, 2
3:  movi    a6, 42
    blt     a9, a6, 4f
    movi    a5, 0
    addi    a4, a4, -4
4:  l32i    a6, a1, 24
    addx2   a4, a4, a6
    l16ui   a4, a4, 0
    call0   .Ldot
.Lnext_spark:
    addi    a10, a10, -1
    bnez    a10, .Lsparkle
.Ldone:
    l32i    a0, a1, 0
    l32i    a12, a1, 4
    l32i    a13, a1, 8
    l32i    a14, a1, 12
    l32i    a15, a1, 16
    l32i    a5, a1, 20
    addi    a1, a1, 48
    ret

/* a2 = x, a3 = y, a4 = RGB565, a5 = sprite. Clobbers only a6..a8.
 * Leave room for the four arms, and keep both status areas unobstructed. */
.balign 4
.Ldot:
    addi    a6, a2, -4
    movi    a7, 72
    bgeu    a6, a7, .Loff
    addi    a6, a3, -14
    movi    a7, 177
    bgeu    a6, a7, .Loff
    movi    a6, COLS
    mull    a6, a6, a3
    add     a6, a6, a2
    add     a7, a6, a15
    l8ui    a7, a7, 0
    beqz    a7, 1f
    addi    a7, a7, -90
    bgeui   a7, 3, .Loff
1:  addx8   a6, a6, a14
    beqi    a5, 3, .Lring
    s16i    a4, a6, 2
    s16i    a4, a6, 4
    beqz    a5, .Loff
    s16i    a4, a6, 0
    s16i    a4, a6, 6
    beqi    a5, 1, .Loff
.Lring:
    movi    a7, COLS * 8
    add     a8, a6, a7
    s16i    a4, a8, 2
    s16i    a4, a8, 4
    sub     a8, a6, a7
    s16i    a4, a8, 2
    s16i    a4, a8, 4
    addi    a8, a6, -4
    s16i    a4, a8, 0
    s16i    a4, a8, 2
    s16i    a4, a6, 8
    s16i    a4, a6, 10
.Loff:
    ret
