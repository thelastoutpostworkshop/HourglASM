/* One four-pixel colour swatch per cell. A second static byte plane shades
 * the sand and air without changing the collision grid or grain identity. */
.include "layout.inc"

.section .bss
.balign 64
.global pixels
pixels: .space CELLS * 8
/* The second internal plane doubles as working memory during Timer
 * and in the reduced display mode on boards without external memory.
 * Free Play moves simulation state to PSRAM before enabling this plane. */
.global pixels2, cells, speeds
pixels2:
cells:  .space CELLS * 2            /* outline, then lighting */
speeds: .space FINE_SIZE
/* Menus and Digital Rain use single-plane scanout. The tail of pixels2 fits a
 * complete 160x205 indexed page without touching either particle grid. */
.global page_pixels
page_pixels: .space CELLS * 2
.if CELLS * 2 + FINE_SIZE + CELLS * 2 != CELLS * 8
    .error "Working memory must fit exactly in the second RGB plane"
.endif
.balign 4
.Llit:     .space 1024
.Lphase:   .space 4
.Lspark:   .space 8                 /* Last impact pixel pointer and age */

.section .rodata
.include "palettes.inc"
.Lmetal:
.byte 106,107,108,109,110,111,110,109,109,108,108,109,110,111,110,109,108,107

.section .text
.global glass_init
.balign 4
glass_init:
    movi    a7, cells
    movi    a8, 0x873ea51b
    movi    a2, 0
    movi    a3, .Lphase
    s32i    a2, a3, 0
    movi    a3, .Lspark
    s32i    a2, a3, 0
.Lrow:
    addi    a5, a2, -MID
    abs     a5, a5
    /* Keep the metered waist and both chambers mirror symmetric. */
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
    movi    a10, COLS - 1
    sub     a10, a10, a3
    min     a10, a10, a3
    neg     a10, a10
    addi    a10, a10, COLS / 2 - 1   /* d from the centre seam */
    movi    a11, 90
    bge     a5, a11, .Lcap
    sub     a6, a10, a4
    bltz    a6, .Linside
    movi    a11, 36
    bge     a10, a11, .Lpost
    movi    a11, 40
    bge     a3, a11, .Lright
    movi    a9, 96
    beqz    a6, .Lwall
    movi    a9, 98
    beqi    a6, 1, .Lwall
    movi    a9, 94
    beqi    a6, 2, .Lwall
    j       .Lhalo
.Lright:
    movi    a9, 97
    beqz    a6, .Lwall
    movi    a9, 99
    beqi    a6, 1, .Lwall
    movi    a9, 95
    beqi    a6, 2, .Lwall
.Lhalo:
    movi    a9, 91
    blti    a6, 6, .Lwall
    movi    a9, 90
    j       .Lwall
.Lpost:
    addi    a6, a10, -36
    movi    a9, 90
    beqi    a6, 3, .Lwall
    addi    a9, a6, 100
    movi    a11, 40
    bge     a3, a11, 1f
    movi    a9, 102
    sub     a9, a9, a6
1:  /* Decorative ferrules at the waist, shoulders and cap joints. */
    movi    a11, 42
    remu    a6, a5, a11
    beqz    a6, 2f
    movi    a11, 41
    beq     a6, a11, 3f
    bnei    a6, 1, .Lwall
3:  movi    a9, 105
    j       .Lwall
2:  movi    a9, 103
    j       .Lwall

.Lcap:
    /* Mirror top and bottom end plates around the waist. */
    addi    a6, a5, -90
    movi    a9, 90
    beqi    a6, 12, .Lwall
    movi    a11, 39
    beq     a10, a11, .Lwall
    bnez    a6, 1f
    movi    a11, 35
    bge     a10, a11, .Lwall
    movi    a9, 112
    j       .Lwall
1:  movi    a9, 105
    beqi    a6, 1, .Lwall
    movi    a9, 111
    movi    a11, 11
    beq     a6, a11, .Lwall
    movi    a11, 22
    bge     a10, a11, .Lbrass
    movi    a9, 113
    beqi    a6, 2, .Lwall
    beqi    a6, 10, .Lwall
    movi    a9, 114
    j       .Lwall
.Lbrass:
    movi    a9, 113
    beq     a10, a11, .Lwall
    /* Recessed studs. */
    addi    a11, a10, -30
    abs     a11, a11
    addi    a9, a6, -6
    abs     a9, a9
    add     a9, a9, a11
    bgei    a9, 3, .Lbrushed
    beqz    a9, .Lstud
    movi    a9, 107
    blti    a6, 7, .Lwall
.Lstud:
    movi    a9, 111
    j       .Lwall
.Lbrushed:
    movi    a9, .Lmetal + 39
    sub     a9, a9, a10
    l8ui    a9, a9, 0
    j       .Lwall
.Linside:
    /* The radiused reflection tracks the width of the glass. Darken
     * the first cells along both edges, then add narrow bands of light. */
    neg     a6, a6
    movi    a9, 9
    beqi    a6, 1, .Lseed
    movi    a9, 18
    beqi    a6, 2, .Lseed
    movi    a9, 27
    blti    a4, 8, .Lseed
    slli    a6, a6, 5
    quou    a6, a6, a4
    movi    a9, 36
    blti    a6, 4, .Lseed
    movi    a9, 0
    bgei    a6, 12, .Lseed
    movi    a11, 40
    blt     a3, a11, .Lreflect
    /* A softer reflected line opposite the primary light. */
    bnei    a6, 5, .Lseed
    movi    a9, 45
    j       .Lseed
.Lreflect:
    /* A parabolic streak narrows and bends back toward the rim. */
    addi    a11, a5, -62
    abs     a11, a11
    mull    a9, a11, a11
    srli    a9, a9, 8
    addi    a6, a6, -9
    add     a6, a6, a9
    abs     a6, a6
    movi    a9, 0
    bgei    a6, 3, .Lseed
    movi    a9, 45
    bgei    a6, 2, .Lseed
    movi    a9, 54
    bnez    a6, .Lseed
    bgei    a11, 16, .Lseed
    movi    a9, 63
    bgei    a11, 8, .Lseed
    movi    a9, 72
.Lseed:
    mov     a6, a9
    movi    a9, EMPTY
    movi    a11, 40
    blt     a2, a11, .Lput
    movi    a11, MID
    bge     a2, a11, .Lput
    movi    a11, 1664525
    mull    a8, a8, a11
    movi    a11, 1013904223
    add     a8, a8, a11
    extui   a9, a8, 29, 3
    addi    a9, a9, 1
    j       .Lput
.Lwall:
    movi    a6, 0
.Lput:
    s8i     a9, a7, 0
    movi    a11, CELLS
    add     a11, a7, a11
    s8i     a6, a11, 0
    addi    a7, a7, 1
    addi    a3, a3, 1
    movi    a11, COLS
    blt     a3, a11, .Lcol
    addi    a2, a2, 1
    movi    a11, ROWS
    blt     a2, a11, .Lrow
    ret

/* Pulse the glass on expiry without modifying the active or stored theme. */
.balign 4
.Lglow:
    /* Enter at the current colours. A triangle wave mixes to the glow
     * and back in 64 draws. The full scale is 32, not 31. */
    movi    a2, .Lphase
    l32i    a3, a2, 0
    addi    a4, a3, 1
    extui   a4, a4, 0, 6
    s32i    a4, a2, 0
    addi    a12, a3, -32
    abs     a12, a12
    movi    a13, 32
    sub     a13, a13, a12
    movi    a2, .Llit
    movi    a3, 256
1:  l32i    a4, a5, 0
    s32i    a4, a2, 0
    addi    a5, a5, 4
    addi    a2, a2, 4
    addi    a3, a3, -1
    bnez    a3, 1b
    addmi   a5, a5, -1024
    movi    a2, .Llit + 90 * 8
    movi    a3, .Lpulse
    movi    a6, 10
    movi    a8, 0x07e0f81f          /* Separate channels with five spare bits. */
    movi    a11, 90 * 8
    add     a11, a11, a5
2:  l8ui    a4, a3, 0
    addx8   a4, a4, a5
    l16ui   a7, a4, 0
    slli    a9, a7, 16
    or      a7, a7, a9
    and     a7, a7, a8
    mull    a7, a7, a13
    movi    a10, 4
3:  l16ui   a4, a11, 0
    slli    a9, a4, 16
    or      a4, a4, a9
    and     a4, a4, a8
    mull    a4, a4, a12
    add     a4, a4, a7
    srli    a4, a4, 5
    and     a4, a4, a8
    extui   a9, a4, 16, 16
    or      a4, a4, a9
    s16i    a4, a2, 0
    addi    a11, a11, 2
    addi    a2, a2, 2
    addi    a10, a10, -1
    bnez    a10, 3b
    addi    a3, a3, 1
    addi    a6, a6, -1
    bnez    a6, 2b
    movi    a5, .Llit
    ret

.global draw
.balign 4
draw:
    movi    a2, state
    movi    a4, pixels
    s32i    a4, a2, CANVAS
    l32i    a3, a2, SCREEN
    addi    a4, a3, -1
    bgeui   a4, 3, 1f
    j       ui_draw
1:  movi    a4, 0
    s32i    a4, a2, UI_KEY
    s32i    a4, a2, PAGE_PALETTE
    beqz    a3, 1f
    j       saver_draw
1:  l32i    a3, a2, HIRES
    beqz    a3, 2f
    movi    a4, psram_status
    l32i    a4, a4, 0
    beqz    a4, 2f
    movi    a4, EXT_CANVAS
    s32i    a4, a2, CANVAS
2:  addi    a1, a1, -16
    s32i    a0, a1, 0
    s32i    a12, a1, 4
    s32i    a13, a1, 8
    movi    a5, .Lthemes
    movi    a6, state
    l32i    a7, a6, PALETTE
    slli    a7, a7, 10
    add     a5, a5, a7
    l32i    a7, a6, FINISHED
    bnez    a7, 1f
    movi    a2, .Lphase
    s32i    a7, a2, 0
    j       .Lready
1:  call0   .Lglow
.Lready:
    movi    a6, state
    l32i    a2, a6, BACKDROP
    l32i    a3, a6, CANVAS
    movi    a4, CELLS
    add     a4, a4, a2
    mov     a6, a4
    movi    a7, MID * COLS
    add     a7, a7, a2
    movi    a8, 0
    movi    a9, 0
    movi    a12, 0
    movi    a13, speeds
    sub     a13, a13, a2
.Lpaint:
    l8ui    a10, a2, 0
    l8ui    a11, a4, 0
    add     a11, a11, a10
    addx8   a11, a11, a5
    addi    a10, a10, -1
    bltui   a10, LAST_GRAIN, .Lgrain
.Lpixels:
    l32i    a10, a11, 0
    l32i    a11, a11, 4
    s32i    a10, a3, 0
    s32i    a11, a3, 4
    addi    a2, a2, 1
    addi    a4, a4, 1
    addi    a3, a3, 8
    bltu    a2, a6, .Lpaint
    movi    a2, state
    s32i    a8, a2, TOTAL
    s32i    a9, a2, UPPER
    call0   effects_draw
    movi    a2, state
    l32i    a2, a2, HIRES
    bnez    a2, 1f
    call0   .Lglitter
    mov     a2, a5
    call0   draw_hud
    call0   gesture_draw
    j       2f
1:  mov     a12, a5
    call0   free_hud
    call0   gesture_draw
    mov     a2, a12
    call0   fine_draw
2:
    l32i    a13, a1, 8
    l32i    a12, a1, 4
    l32i    a0, a1, 0
    addi    a1, a1, 16
    ret
.Lgrain:
    add     a10, a2, a13
    l8ui    a10, a10, 0
    addi    a8, a8, 1
    bbci    a10, 7, 1f
    mov     a12, a3
1:  bgeu    a2, a7, .Lpixels
    addi    a9, a9, 1
    j       .Lpixels

/* A small four-point glint blossoms and fades on actual fast impacts.
 * The outer frame guarantees space for two pixels in every direction. */
.balign 4
.Lglitter:
    movi    a2, .Lspark
    beqz    a12, 1f
    s32i    a12, a2, 0
    movi    a3, 0
    s32i    a3, a2, 4
1:  l32i    a3, a2, 0
    beqz    a3, 4f
    l32i    a4, a2, 4
    bgei    a4, 6, 4f
    addi    a4, a4, 1
    s32i    a4, a2, 4
    addi    a6, a4, -1
    srli    a6, a6, 1
    addx8   a6, a6, a5
    l32i    a7, a6, 120 * 8
    s32i    a7, a3, 0
    s32i    a7, a3, 4
    blti    a4, 2, 4f
    bgei    a4, 5, 4f
    movi    a8, COLS * 8
    sub     a9, a3, a8
    s32i    a7, a9, 0
    s32i    a7, a9, 4
    add     a9, a3, a8
    s32i    a7, a9, 0
    s32i    a7, a9, 4
    addi    a9, a3, -4
    s32i    a7, a9, 0
    s32i    a7, a3, 8
4:  ret
