/* Cell values double as palette indices. Zero is air, 1..8 are grains.
 * All higher indices are immovable, including the outermost row/column.
 * Physics can thus check three neighbours without testing boundaries. */
.include "layout.inc"
.equ SKY,      9
.equ RIM,     10
.equ GLINT,   11
.equ SHADOW,  12
.equ BRASS,   13
.equ GOLD,    14
.equ BRONZE,  15
.equ POST,    16

.section .bss
.balign 64
.global pixels
pixels: .space CELLS * 8
.global cells
cells:  .space CELLS

.section .rodata
.balign 4
/* A pair of RGB565 pixels per entry. Subtle variation inside each grain. */
.Lglass:
    .short 0x08e6, 0x08e6                        /* Air */
    .space 8 * 4                                 /* Separate sand palettes */
    .short 0x0063, 0x0063,  0x3cb4, 0x3cb4       /* Night, glass */
    .short 0xaf5e, 0xaf5e,  0x19eb, 0x19eb       /* Reflection, shadow */
    .short 0xbc66, 0xbc66,  0xff32, 0xff32       /* Brass, gold */
    .short 0x6a45, 0x6a45,  0x5246, 0x5246       /* Bronze, post */
.Lsand:
    .short 0x08e6, 0x08e6
    .short 0xfca4, 0xf484,  0xff0c, 0xfeec       /* Amber */
    .short 0xfd86, 0xfd86,  0xfe49, 0xfde8
    .short 0xfd44, 0xfd05,  0xfe08, 0xfe08
    .short 0xfd86, 0xfd66,  0xff52, 0xff31
    .short 0x08e6, 0x08e6
    .short 0x05bc, 0x059b,  0x2f9e, 0x2f5e       /* Lagoon */
    .short 0x063b, 0x063b,  0x271d, 0x1efc
    .short 0x05fb, 0x05db,  0x0ebb, 0x0ebb
    .short 0x165b, 0x163b,  0xafff, 0x9fff
    .short 0x08e6, 0x08e6
    .short 0xe1f2, 0xe1d2,  0xfcfa, 0xfcba       /* Rose */
    .short 0xeb36, 0xeb36,  0xfc37, 0xfbd7
    .short 0xf2b4, 0xf294,  0xfb96, 0xfb96
    .short 0xf336, 0xf316,  0xfebc, 0xfe7c

.section .text
.global glass_init
.balign 4
glass_init:
    movi    a7, cells
    movi    a8, 0x873ea51b
    movi    a2, 0
.Lrow:
    addi    a5, a2, -MID
    abs     a5, a5
    /* Half-width = min(34, 1 + floor(3*distance/4)). The curve near
     * the end caps rounds the shoulders. The waist is two cells wide. */
    addx2   a4, a5, a5
    srli    a4, a4, 2
    addi    a4, a4, 1
    movi    a6, 34
    min     a4, a4, a6
    addi    a6, a5, -76
    bltz    a6, 1f
    mull    a6, a6, a6
    srli    a6, a6, 5
    sub     a4, a4, a6
1:  movi    a3, 0
.Lcol:
    /* Mirror about the seam between columns 39 and 40. */
    movi    a10, COLS - 1
    sub     a10, a10, a3
    min     a10, a10, a3
    neg     a10, a10
    addi    a10, a10, COLS / 2 - 1
    movi    a9, SKY
    movi    a11, 90
    bge     a5, a11, .Lcap
    sub     a6, a10, a4
    bltz    a6, .Linside
    movi    a9, SHADOW
    beqz    a6, .Lput
    movi    a9, RIM
    bnei    a6, 1, .Louter
    movi    a11, COLS / 2
    bge     a3, a11, .Lput
    movi    a9, GLINT
    j       .Lput
.Louter:
    movi    a9, SKY
    movi    a11, 37
    bne     a10, a11, .Lput
    movi    a9, POST
    extui   a6, a5, 0, 4
    bnez    a6, .Lput
    movi    a9, BRASS
    j       .Lput
.Lcap:
    addi    a6, a5, -90
    bgei    a6, 8, .Lput
    movi    a11, 38
    bgei    a6, 2, 1f
    movi    a11, 34
1:  blt     a11, a10, .Lput
    movi    a9, GOLD
    beqi    a6, 2, .Lput
    beqi    a6, 6, .Lput
    movi    a9, BRONZE
    beqz    a6, .Lput
    beqi    a6, 7, .Lput
    movi    a9, BRASS
    j       .Lput
.Linside:
    movi    a9, EMPTY
    movi    a11, 40
    blt     a2, a11, .Lput
    movi    a11, MID
    bge     a2, a11, .Lput
    /* A grain retains its shade as it moves. */
    movi    a11, 1664525
    mull    a8, a8, a11
    movi    a11, 1013904223
    add     a8, a8, a11
    extui   a9, a8, 29, 3
    addi    a9, a9, 1
.Lput:
    s8i     a9, a7, 0
    addi    a7, a7, 1
    addi    a3, a3, 1
    movi    a11, COLS
    blt     a3, a11, .Lcol
    addi    a2, a2, 1
    movi    a11, ROWS
    blt     a2, a11, .Lrow
    ret

/* Paint each cell as two packed pixel pairs. Count grains in the same
 * pass so the serial output measures the live lattice, not an estimate. */
.global draw
.balign 4
draw:
    movi    a2, cells
    movi    a3, pixels
    movi    a4, .Lglass
    movi    a5, .Lsand
    movi    a6, state
    l32i    a6, a6, PALETTE
    movi    a7, 36
    mull    a6, a6, a7
    add     a5, a5, a6
    movi    a6, cells + CELLS
    movi    a7, cells + MID * COLS
    movi    a8, 0
    movi    a9, 0
.Lpaint:
    l8ui    a10, a2, 0
    addx4   a11, a10, a4
    addi    a10, a10, -1
    bgeui   a10, LAST_GRAIN, 1f
    addx4   a11, a10, a5
    addi    a11, a11, 4
    addi    a8, a8, 1
    bgeu    a2, a7, 1f
    addi    a9, a9, 1
1:  l32i    a10, a11, 0
    s32i    a10, a3, 0
    s32i    a10, a3, 4
    addi    a2, a2, 1
    addi    a3, a3, 8
    bltu    a2, a6, .Lpaint
    movi    a2, state
    s32i    a8, a2, TOTAL
    s32i    a9, a2, UPPER
    ret
