/* Tiny column-major bitmap font. All coordinates use 4x4 display cells.
 * A signed pixel stride rotates the entire overlay as the board turns. */
.include "layout.inc"

.section .rodata
.Ldigits:
    .byte 62,65,65,65,62,0      /* 0 */
    .byte 0,66,127,64,0,0
    .byte 66,97,81,73,70,0
    .byte 33,65,73,77,51,0
    .byte 24,20,18,127,16,0
    .byte 39,69,69,69,57,0
    .byte 60,74,73,73,48,0
    .byte 1,113,9,5,3,0
    .byte 54,73,73,73,54,0
    .byte 6,73,73,41,30,0       /* 9 */
    .byte 0,0,34,0,0,0          /* : */
    .byte 0,0,64,0,0,0          /* . */
    .byte 15,48,64,48,15,0      /* V */
.Lpause:
    .byte 62,0,62
/* Compact labels only appear when no battery reading is available. */
.equ A, 30 | (5 << 8) | (30 << 16)
.equ B, 31 | (21 << 8) | (10 << 16)
.equ C, 14 | (17 << 8) | (17 << 16)
.equ D, 31 | (17 << 8) | (14 << 16)
.equ E, 31 | (21 << 8) | (17 << 16)
.equ H, 31 | (4 << 8) | (31 << 16)
.equ I, 17 | (31 << 8) | (17 << 16)
.equ K, 31 | (4 << 8) | (27 << 16)
.equ L, 31 | (16 << 8) | (16 << 16)
.equ M, 31 | (2 << 8) | (31 << 16)
.equ N, 31 | (6 << 8) | (31 << 16)
.equ O, 14 | (17 << 8) | (14 << 16)
.equ P, 31 | (5 << 8) | (2 << 16)
.equ R, 31 | (5 << 8) | (26 << 16)
.equ S, 18 | (21 << 8) | (9 << 16)
.equ T, 1 | (31 << 8) | (1 << 16)
.equ U, 15 | (16 << 8) | (15 << 16)
.equ V, 7 | (24 << 8) | (7 << 16)
.equ Y, 3 | (28 << 8) | (3 << 16)
.balign 4
.Lnames:
    .long 6,S,A,H,A,R,A,0,0,0,0,0
    .long 6,A,R,C,T,I,C,0,0,0,0,0
    .long 7,V,O,L,C,A,N,O,0,0,0,0
    .long 9,C,Y,B,E,R,P,U,N,K,0,0
    .long 6,C,O,S,M,I,C,0,0,0,0,0
    .long 11,R,A,D,I,O,A,C,T,I,V,E

.section .text
/* a2 = active palette. Clock in the top end plate, voltage in the other. */
.global draw_hud
.balign 4
draw_hud:
    addi    a1, a1, -32
    s32i    a0, a1, 0
    s32i    a12, a1, 4
    s32i    a13, a1, 8
    s32i    a14, a1, 12
    s32i    a15, a1, 16
    movi    a12, state
    mov     a13, a2
    movi    a6, pixels
    movi    a7, 8
    l32i    a2, a12, HUD_FLIP
    beqz    a2, 1f
    movi    a6, pixels + (CELLS - 1) * 8
    neg     a7, a7
1:  movi    a8, COLS
    mull    a8, a8, a7
    l32i    a2, a12, REMAIN
    movi    a3, 60
    quou    a4, a2, a3
    remu    a2, a2, a3
    movi    a3, 10
    quou    a5, a4, a3
    s8i     a5, a1, 20
    remu    a5, a4, a3
    s8i     a5, a1, 21
    s8i     a3, a1, 22
    quou    a5, a2, a3
    s8i     a5, a1, 23
    remu    a5, a2, a3
    s8i     a5, a1, 24
    l32i    a4, a13, 118 * 8
    movi    a14, 3 * COLS + 25
    call0   .Lnumber

    l32i    a2, a12, PAUSED
    beqz    a2, .Lbottom
    l32i    a4, a13, 119 * 8
    movi    a2, 3 * COLS + 20
    movi    a3, .Lpause
    movi    a5, 3
    call0   .Lcolumns
    movi    a2, 3 * COLS + 57
    movi    a3, .Lpause
    movi    a5, 3
    call0   .Lcolumns

.Lbottom:
    l32i    a4, a13, 119 * 8
    l32i    a2, a12, BATTERY
    beqz    a2, .Llabel
    /* Convert mV to V with two decimal places. */
    addi    a2, a2, 5
    movi    a3, 10
    quou    a2, a2, a3
    remu    a5, a2, a3
    s8i     a5, a1, 23
    quou    a2, a2, a3
    remu    a5, a2, a3
    s8i     a5, a1, 22
    quou    a5, a2, a3
    s8i     a5, a1, 20
    movi    a5, 11
    s8i     a5, a1, 21
    movi    a5, 12
    s8i     a5, a1, 24
    movi    a14, (ROWS - 10) * COLS + 25
    call0   .Lnumber
    j       .Ldone
.Llabel:
    l32i    a2, a12, PALETTE
    movi    a3, .Lnames
    movi    a5, 48
    mull    a2, a2, a5
    add     a3, a3, a2
    l32i    a5, a3, 0
    addi    a3, a3, 4
    movi    a2, (ROWS - 9) * COLS + 40
    slli    a5, a5, 2
    srli    a9, a5, 1
    sub     a2, a2, a9
    call0   .Lcolumns
.Ldone:
    l32i    a0, a1, 0
    l32i    a12, a1, 4
    l32i    a13, a1, 8
    l32i    a14, a1, 12
    l32i    a15, a1, 16
    addi    a1, a1, 32
    ret

.balign 4
.Lnumber:
    s32i    a0, a1, 28
    movi    a15, 0
1:  add     a2, a1, a15
    l8ui    a2, a2, 20
    addx2   a2, a2, a2
    movi    a3, .Ldigits
    addx2   a3, a2, a3
    mov     a2, a14
    movi    a5, 5
    call0   .Lcolumns
    addi    a14, a14, 6
    addi    a15, a15, 1
    blti    a15, 5, 1b
    l32i    a0, a1, 28
    ret

/* a2 start cell, a3 columns, a4 colour, a5 width.
 * a6 origin, a7 signed column stride, a8 signed row stride. */
.balign 4
.Lcolumns:
    mull    a2, a2, a7
    add     a2, a2, a6
1:  l8ui    a10, a3, 0
    mov     a11, a2
2:  bbci    a10, 0, 3f
    s32i    a4, a11, 0
    s32i    a4, a11, 4
3:  srli    a10, a10, 1
    add     a11, a11, a8
    bnez    a10, 2b
    add     a2, a2, a7
    addi    a3, a3, 1
    addi    a5, a5, -1
    bnez    a5, 1b
    ret
