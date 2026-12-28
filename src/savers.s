/* Full-screen artwork in internal RAM. Raster effects use 40 x 102 tiles
 * (each 8 x 8 on the panel), vectors use a square 80 x 205 lattice.
 * Only one scene runs at once. The largest backing store is two Life
 * generations with dead borders. None of these writes touch the sand. */
.include "layout.inc"
.equ TILE_W, 40
.equ TILE_H, 102
.equ PITCH, 42
.equ FIELD, PITCH * (TILE_H + 2)
.section .bss
.balign 4
.Lscene: .space 4                 /* one-based, BSS starts at zero */
.Lclock: .space 4
.Lwork:  .space FIELD * 2

.section .rodata
.balign 4
.global wave_q7
wave_q7:                          /* 256 phases, signed Q7 */
    .byte 0,3,6,9,12,16,19,22,25,28,31,34,37,40,43,46
    .byte 49,51,54,57,60,63,65,68,71,73,76,78,81,83,85,88
    .byte 90,92,94,96,98,100,102,104,106,107,109,111,112,113,115,116
    .byte 117,118,120,121,122,122,123,124,125,125,126,126,126,127,127,127
    .byte 127,127,127,127,126,126,126,125,125,124,123,122,122,121,120,118
    .byte 117,116,115,113,112,111,109,107,106,104,102,100,98,96,94,92
    .byte 90,88,85,83,81,78,76,73,71,68,65,63,60,57,54,51
    .byte 49,46,43,40,37,34,31,28,25,22,19,16,12,9,6,3
    .byte 0,-3,-6,-9,-12,-16,-19,-22,-25,-28,-31,-34,-37,-40,-43,-46
    .byte -49,-51,-54,-57,-60,-63,-65,-68,-71,-73,-76,-78,-81,-83,-85,-88
    .byte -90,-92,-94,-96,-98,-100,-102,-104,-106,-107,-109,-111,-112,-113,-115,-116
    .byte -117,-118,-120,-121,-122,-122,-123,-124,-125,-125,-126,-126,-126,-127,-127,-127
    .byte -127,-127,-127,-127,-126,-126,-126,-125,-125,-124,-123,-122,-122,-121,-120,-118
    .byte -117,-116,-115,-113,-112,-111,-109,-107,-106,-104,-102,-100,-98,-96,-94,-92
    .byte -90,-88,-85,-83,-81,-78,-76,-73,-71,-68,-65,-63,-60,-57,-54,-51
    .byte -49,-46,-43,-40,-37,-34,-31,-28,-25,-22,-19,-16,-12,-9,-6,-3
.balign 4
.global rain_palette
rain_palette:
    .irp color,0x0043,0xefff,0xbffd,0x87fb,0x57f8,0x2fd5,0x07b2,0x06b0,0x05ae,0x052d,0x048c,0x03cb,0x0329,0x0288,0x01e6,0x0145,0x00a3
        .short \color,\color
    .endr
.Lnebula:
    .short 0x0044,0x0085,0x00a7,0x00c9,0x08eb,0x090c,0x094e,0x0970
    .short 0x1192,0x11b3,0x1254,0x12d5,0x1376,0x0bf7,0x0c98,0x0d18
    .short 0x0db9,0x0e5a,0x0edb,0x26fb,0x46fb,0x5f1b,0x7f1a,0x973a
    .short 0xaf3a,0xcf5a,0xe75a,0xff7a,0xfed8,0xfe57,0xfdd6,0xfd54
    .short 0xfcd3,0xfc31,0xfbb0,0xfb2e,0xfaad,0xf26e,0xea4f,0xe210
    .short 0xd9f1,0xd1d2,0xc992,0xc173,0xb934,0xb115,0xa0f5,0x98f5
    .short 0x88d4,0x80d4,0x70d4,0x60b3,0x58b3,0x48b3,0x4092,0x3891
    .short 0x308f,0x288d,0x206c,0x186a,0x1068,0x1067,0x0865,0x0044
.Lcoal:
    .short 0x0023,0x0023,0x0823,0x0823,0x0823,0x0824,0x0824,0x0824
    .short 0x1024,0x1824,0x1825,0x2025,0x2825,0x3025,0x3825,0x4025
    .short 0x4026,0x5045,0x5845,0x6045,0x6865,0x7065,0x8085,0x8885
    .short 0x90a5,0x98a4,0xa8c4,0xb0e3,0xb903,0xc102,0xd122,0xd942
    .short 0xe161,0xe1a1,0xe9e1,0xea21,0xf261,0xf2a1,0xfac0,0xfb00
    .short 0xfb60,0xfba1,0xfc01,0xfc61,0xfcc1,0xfd02,0xfd62,0xfdc2
    .short 0xfde3,0xfe24,0xfe45,0xfe66,0xfea7,0xfec8,0xfee9,0xff0a
    .short 0xff2c,0xff4e,0xff70,0xff92,0xff94,0xffb6,0xffd8,0xfffa
.Lwax:
    .short 0x0826,0x0826,0x1047,0x1047,0x1848,0x1869,0x2089,0x28aa
    .short 0x30ca,0x38eb,0x410b,0x490c,0x590c,0x690c,0x710c,0x80ec
    .short 0x910c,0xa94c,0xb98c,0xd1cc,0xea2c,0xfa6c,0xfacc,0xfb0b
    .short 0xfb6a,0xfbc9,0xfc28,0xfc68,0xfca8,0xfcc9,0xfd09,0xfd4a
    .short 0xfd4a,0xfce9,0xfc89,0xfc29,0xfbc9,0xfb69,0xfb29,0xfac9
    .short 0xfa8a,0xfa2a,0xf9eb,0xf9ab,0xf18b,0xf16a,0xe94a,0xe90a
    .short 0xe94a,0xf18a,0xf1c9,0xfa09,0xfa48,0xfa88,0xfac8,0xfb08
    .short 0xfb48,0xfb88,0xfbe8,0xfc69,0xfceb,0xfd8c,0xfe0e,0xfe8f
.Lculture:
    .short 0x0864,0xffff,0x1929,0xaffb,0x49d2,0x4f7a,0xc313,0x067a
.Lglow_ink:
    .short 0x0847,0x10ca,0x192e,0x21b1,0x39f3,0x4a55,0x6298,0x5319
    .short 0x439b,0x341d,0x4cdd,0x5d9e,0x765f,0xa6df,0xcf5f,0xffdf
.Lrunes:
    .ascii "0123456789ABCDEFGHJKLMNPRSTUVWXY"
.Ledges:
    .byte 0,1, 2,3, 4,5, 6,7, 0,2, 1,3, 4,6, 5,7, 0,4, 1,5, 2,6, 3,7

.section .text
.macro sine dst,phase,base
    extui   \dst, \phase, 0, 8
    add     \dst, \dst, \base
    l8ui    \dst, \dst, 0
    sext    \dst, \dst, 7
.endm
.macro next_rand seed,tmp
    movi    \tmp, 1664525
    mull    \seed, \seed, \tmp
    movi    \tmp, 1013904223
    add     \seed, \seed, \tmp
.endm

.global saver_draw
.balign 4
saver_draw:
    addi    a1, a1, -64
    s32i    a0, a1, 0
    s32i    a12, a1, 4
    s32i    a13, a1, 8
    s32i    a14, a1, 12
    s32i    a15, a1, 16
    movi    a2, state
    l32i    a2, a2, SAVER_ID
    movi    a3, .Lscene
    l32i    a4, a3, 0
    addi    a5, a2, 1
    l32i    a12, a3, 4
    beq     a4, a5, 1f
    s32i    a5, a3, 0
    movi    a12, 0
1:  addi    a4, a12, 1
    s32i    a4, a3, 4
    movi    a13, .Lwork
    movi    a14, pixels
    movi    a15, wave_q7
    beqi    a2, 3, .Lplasma
    beqi    a2, 4, .Lfire
    beqi    a2, 5, .Llava
    beqi    a2, 6, .Llife
    beqz    a2, .Lrain
    /* Clear the common night sky eight physical pixels at a time. */
    movi    a3, 0x00430043
    mov     a4, a14
    movi    a5, pixels + CELLS * 8
2:  s32i    a3, a4, 0
    s32i    a3, a4, 4
    s32i    a3, a4, 8
    s32i    a3, a4, 12
    addi    a4, a4, 16
    bltu    a4, a5, 2b
    beqi    a2, 1, .Lcube
    j       .Lwarp

/* Digital Rain. Sixteen columns, four speeds and independent phases.
 * Each 20-pixel column has room for eight two-pixel dots plus gutters. */
.Lrain:
    /* Switch away from the Free Play plane before borrowing its tail.
     * Never clear the visible frame while the panel is scanning it. */
    call0   lcd_planes             /* a2 = 0 (Digital Rain) */
    movi    a14, page_pixels
    mov     a3, a14
    movi    a4, page_pixels + CELLS * 2
    movi    a5, 0
1:  s32i    a5, a3, 0
    s32i    a5, a3, 4
    s32i    a5, a3, 8
    s32i    a5, a3, 12
    addi    a3, a3, 16
    bltu    a3, a4, 1b
    movi    a13, 0x69faf34b
    movi    a15, page_pixels + COLS * 2
.Lcolumn:
    next_rand a13,a2
    extui   a3, a13, 24, 2
    addi    a3, a3, 1
    mull    a3, a3, a12
    srli    a3, a3, 1
    extui   a4, a13, 12, 8
    add     a3, a3, a4
    extui   a3, a3, 0, 8
    movi    a4, 0
.Ltail:
    movi    a5, ROWS - 7 + 1
    bge     a3, a5, .Lnext_glyph
    movi    a5, COLS * 2
    mull    a5, a5, a3
    add     a5, a5, a14
    addi    a6, a4, 1             /* 0 is sky, 1..16 fade along a trail */
    /* Carry letters with the trail. Stagger mutations so the entire
     * column doesn't flicker whenever the head advances by one row. */
    add     a7, a13, a4
    next_rand a7,a8
    extui   a8, a7, 16, 6
    add     a8, a8, a12
    srli    a8, a8, 6
    xor     a7, a7, a8
    extui   a7, a7, 0, 5
    movi    a8, .Lrunes
    add     a7, a7, a8
    l8ui    a7, a7, 0
    movi    a8, ui_font - 32 * 8
    addx8   a7, a7, a8
    l8ui    a8, a7, 0
    movi    a9, 10
    sub     a8, a9, a8
    srli    a8, a8, 1
    add     a5, a8, a5
    movi    a8, 7
    movi    a9, COLS * 2
.Lglyph:
    l8ui    a10, a7, 1
    .irp bit,0,1,2,3,4,5,6,7
        bbci    a10, \bit, 1f
        s8i     a6, a5, \bit
1:
    .endr
    addi    a7, a7, 1
    add     a5, a5, a9
    addi    a8, a8, -1
    bnez    a8, .Lglyph
.Lnext_glyph:
    addi    a3, a3, -9
    extui   a3, a3, 0, 8
    addi    a4, a4, 1
    blti    a4, 16, .Ltail
    addi    a14, a14, 10
    bltu    a14, a15, .Lcolumn
    movi    a2, state
    movi    a3, rain_palette
    s32i    a3, a2, PAGE_PALETTE
    j       .Lreturn

/* Projection of two nested cubes. Half-sizes 17 and 9 guarantee every
 * edge remains on-screen even at full foreshortening. No float runtime. */
.Lcube:
    movi    a2, 17
    s32i    a2, a1, 20
    sine    a4,a12,a15
    s32i    a4, a1, 24
    addi    a2, a12, 64
    sine    a4,a2,a15
    s32i    a4, a1, 28
    srli    a2, a12, 1
    add     a2, a2, a12
    sine    a4,a2,a15
    s32i    a4, a1, 32
    addi    a2, a2, 64
    sine    a4,a2,a15
    s32i    a4, a1, 36
    srli    a2, a12, 1
    sine    a4,a2,a15
    srai    a4, a4, 2
    addi    a4, a4, MID
    s32i    a4, a1, 40
    /* Scattered blue stars on the far plane. */
    movi    a4, 0xa9cf8721
    movi    a5, 150
    movi    a6, .Lglow_ink
1:  next_rand a4,a7
    extui   a7, a4, 18, 14
    addx8   a7, a7, a14
    srli    a8, a12, 4
    add     a8, a8, a4
    extui   a8, a8, 0, 3
    addx2   a8, a8, a6
    l16ui   a8, a8, 0
    s16i    a8, a7, 2
    s16i    a8, a7, 4
    addi    a5, a5, -1
    bnez    a5, 1b
.Lproject:
    movi    a2, 0
.Lvertex:
    l32i    a3, a1, 20
    mov     a4, a3
    mov     a5, a3
    bbci    a2, 0, 1f
    neg     a3, a3
1:  bbci    a2, 1, 2f
    neg     a4, a4
2:  bbci    a2, 2, 3f
    neg     a5, a5
3:  /* Yaw X,Z then pitch Y,Z using Q7 sines and cosines. */
    l32i    a6, a1, 24
    l32i    a7, a1, 28
    mull    a8, a3, a7
    mull    a9, a5, a6
    sub     a8, a8, a9
    mull    a9, a3, a6
    mull    a10, a5, a7
    add     a9, a9, a10
    srai    a9, a9, 7
    l32i    a6, a1, 32
    l32i    a7, a1, 36
    mull    a3, a4, a7
    mull    a10, a9, a6
    sub     a3, a3, a10
    mull    a10, a4, a6
    mull    a9, a9, a7
    add     a9, a9, a10
    srai    a9, a9, 7
    addi    a9, a9, 112
    /* Perspective divide. Focal length 128. */
    quos    a8, a8, a9
    quos    a3, a3, a9
    addi    a8, a8, 40
    l32i    a4, a1, 40
    add     a3, a3, a4
    addx8   a4, a2, a13
    s32i    a8, a4, 0
    s32i    a3, a4, 4
    addi    a2, a2, 1
    blti    a2, 8, .Lvertex
    movi    a12, .Ledges
    movi    a15, .Ledges + 24
.Ledge:
    l8ui    a2, a12, 0
    l8ui    a4, a12, 1
    addx8   a2, a2, a13
    addx8   a4, a4, a13
    l32i    a3, a2, 4
    l32i    a5, a4, 4
    l32i    a2, a2, 0
    l32i    a4, a4, 0
    movi    a6, 0x47ff47ff
    l32i    a7, a1, 20
    bgei    a7, 16, 1f
    movi    a6, 0xfabbfabb
1:  call0   .Lline
    addi    a12, a12, 2
    bltu    a12, a15, .Ledge
    l32i    a2, a1, 20
    blti    a2, 16, .Lreturn
    movi    a2, 9
    s32i    a2, a1, 20
    j       .Lproject

/* Signed fixed-point line interpolation. Coordinates have been clipped or
 * bounded by construction. Endpoints get a small white highlight. */
.balign 4
.Lline:
    sub     a4, a4, a2
    sub     a5, a5, a3
    abs     a7, a4
    abs     a8, a5
    max     a7, a7, a8
    movi    a8, 1
    max     a7, a7, a8
    slli    a4, a4, 8
    slli    a5, a5, 8
    quos    a4, a4, a7
    quos    a5, a5, a7
    slli    a2, a2, 8
    slli    a3, a3, 8
    movi    a8, 128
    add     a2, a2, a8
    add     a3, a3, a8
    movi    a8, COLS
    addi    a7, a7, 1
1:  srli    a9, a2, 8
    srli    a10, a3, 8
    mull    a10, a10, a8
    add     a9, a9, a10
    addx8   a9, a9, a14
    s32i    a6, a9, 0
    s32i    a6, a9, 4
    add     a2, a2, a4
    add     a3, a3, a5
    addi    a7, a7, -1
    bnez    a7, 1b
    movi    a6, -1
    s32i    a6, a9, 0
    s32i    a6, a9, 4
    ret

/* Warp. Project 360 random rays from a common vanishing point. Sampling
 * a quadratic trajectory at four recent times makes near trails longer. */
.Lwarp:
    movi    a13, 0x1cf6b849
    movi    a11, 360
    movi    a15, .Lglow_ink
.Lray:
    next_rand a13,a2
    extui   a2, a13, 24, 8
    movi    a3, 80
    mull    a2, a2, a3
    srli    a2, a2, 8
    addi    a2, a2, -40
    extui   a3, a13, 16, 8
    movi    a4, 204
    mull    a3, a3, a4
    srli    a3, a3, 8
    addi    a3, a3, -102
    extui   a4, a13, 8, 8
    addx4   a4, a12, a4
    extui   a4, a4, 0, 8
    addi    a4, a4, -9
    movi    a5, 4
1:  bltz    a4, 2f
    mull    a6, a4, a4
    mull    a7, a6, a2
    mull    a8, a6, a3
    srai    a7, a7, 16
    srai    a8, a8, 16
    addi    a7, a7, 40
    addi    a8, a8, MID
    movi    a9, COLS
    mull    a8, a8, a9
    add     a8, a8, a7
    addx8   a8, a8, a14
    srli    a9, a4, 4
    addi    a6, a5, -1
    sub     a9, a9, a6
    bltz    a9, 2f
    addx2   a9, a9, a15
    l16ui   a9, a9, 0
    s16i    a9, a8, 2
    s16i    a9, a8, 4
    bnei    a5, 1, 2f
    s16i    a9, a8, 0
    s16i    a9, a8, 6
2:  addi    a4, a4, 3
    addi    a5, a5, -1
    bnez    a5, 1b
    addi    a11, a11, -1
    bnez    a11, .Lray
    j       .Lreturn

/* Three interfering sine waves. Cache horizontal terms to leave only
 * one changing lookup per cell in the scan loop. */
.Lplasma:
    movi    a2, 0
    addx2   a3, a12, a12
1:  sine    a4,a3,a15
    add     a5, a2, a13
    s8i     a4, a5, 0
    addi    a3, a3, 4
    addi    a2, a2, 1
    movi    a4, COLS
    blt     a2, a4, 1b
    movi    a2, 0
    movi    a3, .Lnebula
    neg     a4, a12
    mov     a5, a12
.Lwave:
    sine    a6,a4,a15
    sine    a7,a5,a15
    add     a7, a7, a12
    movi    a8, COLS
    mov     a9, a13
1:  extui   a10, a7, 0, 8
    add     a10, a10, a15
    l8ui    a10, a10, 0
    l8ui    a11, a9, 0
    add     a10, a10, a11
    add     a10, a10, a6
    extui   a10, a10, 2, 6
    addx2   a10, a10, a3
    l16ui   a10, a10, 0
    addi    a9, a9, 1
    slli    a11, a10, 16
    or      a10, a10, a11
    s32i    a10, a14, 0
    s32i    a10, a14, 4
    addi    a14, a14, 8
    addi    a7, a7, 3
    addi    a8, a8, -1
    bnez    a8, 1b
    addi    a4, a4, 3
    addi    a5, a5, 1
    addi    a2, a2, 1
    movi    a6, ROWS
    blt     a2, a6, .Lwave
    j       .Lreturn

/* Rising fuel. The two lower lines are mixed with asymmetric noise
 * from a drifting breeze, dissipating energy with increasing height. */
.Lfire:
    movi    a2, 0xab742c33
    add     a2, a2, a12
    bnez    a12, .Lignite
    mov     a3, a13
    movi    a4, 0
    movi    a5, 104
.Lwarm_row:
    movi    a6, PITCH
    srli    a7, a4, 1
1:  s8i     a7, a3, 0
    addi    a3, a3, 1
    addi    a6, a6, -1
    bnez    a6, 1b
    addi    a4, a4, 1
    blt     a4, a5, .Lwarm_row
.Lignite:
    movi    a3, .Lwork + (TILE_H + 1) * PITCH
    movi    a4, PITCH
1:  next_rand a2,a5
    extui   a5, a2, 28, 4
    addi    a5, a5, 48
    s8i     a5, a3, 0
    addi    a3, a3, 1
    addi    a4, a4, -1
    bnez    a4, 1b
    addi    a3, a13, PITCH + 1
    movi    a4, TILE_H
.Lflame_row:
    movi    a5, TILE_W
1:  next_rand a2,a6
    extui   a6, a2, 30, 2
    bnei    a6, 3, 2f
    movi    a6, 1
2:  add     a7, a3, a6
    l8ui    a8, a7, PITCH - 1
    l8ui    a9, a3, PITCH
    add     a8, a8, a9
    srli    a8, a8, 1
    extui   a9, a2, 27, 2
    bnez    a9, 3f
    addi    a8, a8, 1
3:  extui   a9, a2, 24, 1
    sub     a8, a8, a9
    movi    a9, 0
    max     a8, a8, a9
    movi    a9, 63
    min     a8, a8, a9
    s8i     a8, a3, 0
    addi    a3, a3, 1
    addi    a5, a5, -1
    bnez    a5, 1b
    addi    a3, a3, 2
    addi    a4, a4, -1
    bnez    a4, .Lflame_row
    movi    a15, .Lcoal
    addi    a13, a13, PITCH + 1
    j       .Ltiles

/* Soft metaballs. Deposit a squared radial falloff into the shared
 * halfword plane. Intersections add before the wax palette is applied. */
.Llava:
    mov     a2, a13
    movi    a3, .Lwork + FIELD * 2
    movi    a4, 0
1:  s32i    a4, a2, 0
    addi    a2, a2, 4
    bltu    a2, a3, 1b
    movi    a2, 7
.Lblob:
    movi    a3, 97
    mull    a3, a3, a2
    add     a3, a3, a12
    sine    a4,a3,a15
    srai    a4, a4, 4             /* X = 20 +/- 8 */
    addi    a4, a4, 11
    movi    a3, 37
    mull    a3, a3, a2
    srli    a5, a12, 1
    bbci    a2, 0, 1f
    neg     a5, a5
1:  add     a3, a3, a5
    sine    a5,a3,a15
    movi    a6, 40
    mull    a5, a5, a6
    srai    a5, a5, 7             /* Y = 51 +/- 40 */
    addi    a5, a5, 42
    movi    a6, PITCH
    mull    a5, a5, a6
    add     a4, a4, a5
    addx2   a4, a4, a13
    movi    a5, -10
.Lblob_y:
    mull    a6, a5, a5
    movi    a7, 100
    sub     a6, a7, a6
    movi    a7, -10
1:  mull    a8, a7, a7
    sub     a8, a6, a8
    blti    a8, 1, 2f
    mull    a8, a8, a8
    srli    a8, a8, 1
    l16ui   a9, a4, 0
    add     a8, a8, a9
    s16i    a8, a4, 0
2:  addi    a4, a4, 2
    addi    a7, a7, 1
    movi    a9, 11
    blt     a7, a9, 1b
    addi    a4, a4, 2 * (PITCH - 21)
    addi    a5, a5, 1
    blt     a5, a9, .Lblob_y
    addi    a2, a2, -1
    bnez    a2, .Lblob
    /* Collapse to indices in place. The destination always trails the
     * next unread halfword, even in the padded rows. */
    movi    a2, 0
    movi    a3, FIELD
    movi    a4, 63
1:  addx2   a5, a2, a13
    l16ui   a5, a5, 0
    add     a6, a2, a13
    srli    a5, a5, 7
    min     a5, a5, a4
    s8i     a5, a6, 0
    addi    a2, a2, 1
    bltu    a2, a3, 1b
    movi    a15, .Lwax
    addi    a13, a13, PITCH + 1
    j       .Ltiles

/* Conway B3/S23. The low bit is alive, the other bits encode age or
 * three fading generations of history. Never count an afterimage. */
.macro neighbour offset
    l8ui    a7, a3, \offset
    extui   a7, a7, 0, 1
    add     a6, a6, a7
.endm
.Llife:
    movi    a15, .Lculture
    extui   a2, a12, 0, 11
    bnez    a2, .Llife_active
    mov     a2, a13
    movi    a3, .Lwork + FIELD * 2
    movi    a4, 0
1:  s32i    a4, a2, 0
    addi    a2, a2, 4
    bltu    a2, a3, 1b
    addi    a13, a13, PITCH + 1
    mov     a2, a13
    movi    a3, TILE_H
    movi    a4, 0x7c4e6dd9
    add     a4, a4, a12
2:  movi    a5, TILE_W
3:  next_rand a4,a6
    extui   a6, a4, 30, 2
    bnez    a6, 4f
    movi    a6, 1
    s8i     a6, a2, 0
4:  addi    a2, a2, 1
    addi    a5, a5, -1
    bnez    a5, 3b
    addi    a2, a2, 2
    addi    a3, a3, -1
    bnez    a3, 2b
    j       .Ltiles
.Llife_active:
    mov     a3, a13
    movi    a13, .Lwork + FIELD
    bbsi    a12, 3, 1f
    mov     a2, a3
    mov     a3, a13
    mov     a13, a2
1:  addi    a13, a13, PITCH + 1
    extui   a2, a12, 0, 3
    bnez    a2, .Ltiles
    mov     a2, a13
    movi    a4, TILE_H
    movi    a9, 7
.Llife_y:
    movi    a5, TILE_W
.Llife_x:
    movi    a6, 0
    neighbour 0
    neighbour 1
    neighbour 2
    neighbour PITCH
    neighbour PITCH+2
    neighbour 2*PITCH
    neighbour 2*PITCH+1
    neighbour 2*PITCH+2
    l8ui    a7, a3, PITCH+1
    bbci    a7, 0, .Ldead
    beqi    a6, 2, .Lsurvives
    beqi    a6, 3, .Lsurvives
    movi    a7, 6
    j       .Lsave
.Lsurvives:
    addi    a7, a7, 2
    min     a7, a7, a9
    j       .Lsave
.Ldead:
    bnei    a6, 3, 1f
    movi    a7, 1
    j       .Lsave
1:  beqz    a7, .Lsave
    addi    a7, a7, -2
.Lsave:
    s8i     a7, a2, 0
    addi    a2, a2, 1
    addi    a3, a3, 1
    addi    a5, a5, -1
    bnez    a5, .Llife_x
    addi    a2, a2, 2
    addi    a3, a3, 2
    addi    a4, a4, -1
    bnez    a4, .Llife_y

/* Duplicate each tile over two logical lines and eight physical pixels. */
.Ltiles:
    movi    a2, TILE_H
    movi    a3, 640
    mov     a4, a14
.Ltile_row:
    add     a5, a4, a3
    movi    a6, TILE_W
1:  l8ui    a7, a13, 0
    addx2   a7, a7, a15
    l16ui   a7, a7, 0
    addi    a13, a13, 1
    slli    a8, a7, 16
    or      a7, a7, a8
    s32i    a7, a4, 0
    s32i    a7, a4, 4
    s32i    a7, a4, 8
    s32i    a7, a4, 12
    s32i    a7, a5, 0
    s32i    a7, a5, 4
    s32i    a7, a5, 8
    s32i    a7, a5, 12
    addi    a4, a4, 16
    addi    a5, a5, 16
    addi    a6, a6, -1
    bnez    a6, 1b
    mov     a4, a5
    addi    a13, a13, 2
    addi    a2, a2, -1
    bnez    a2, .Ltile_row
    /* Fill the panel's last odd line from its neighbour. */
    sub     a5, a4, a3
    movi    a6, 160
2:  l32i    a7, a5, 0
    s32i    a7, a4, 0
    addi    a5, a5, 4
    addi    a4, a4, 4
    addi    a6, a6, -1
    bnez    a6, 2b
.Lreturn:
    l32i    a0, a1, 0
    l32i    a12, a1, 4
    l32i    a13, a1, 8
    l32i    a14, a1, 12
    l32i    a15, a1, 16
    addi    a1, a1, 64
    ret
