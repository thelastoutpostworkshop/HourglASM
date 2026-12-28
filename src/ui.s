/* Compact 3-by-5 type with two scales, signed strides and alignment.
 * All strings are ASCII and occupy at most nineteen logical characters. */
.include "layout.inc"
.equ BG,        0x0864
.equ SURFACE,   0x10e7
.equ LINE,      0x19cb
.equ INK,       0xefbf
.equ MUTED,     0x8558
.equ SOFT,      0x4af0
.equ CYAN,      0x36de
.equ GOLD,      0xfdc7
.equ RIGHT,     -1
.equ CENTER,    -2

.section .rodata
.balign 4
.Loptions: .long .Lmode,.Lthemes,.Lmaterials,.Ltimes,.Lbrightness,.Ldimming,.Lsavers,.Ltimeout
.Laccent: .short GOLD,0x778f,0xfc45,0xfc5d,0xce3f,0xbfe4
.Lfont:
    .short 0x0000,0x2092,0x0000,0x0000,0x0000,0x52a5,0x6aaa,0x0000
    .short 0x0000,0x0000,0x0000,0x05d0,0x0000,0x01c0,0x2000,0x12a4
    .short 0x7b6f,0x749a,0x73e7,0x79e7,0x49ed,0x79cf,0x7bcf,0x24a7
    .short 0x7bef,0x79ef,0x0410,0x0000,0x4454,0x0000,0x1511,0x0000
    .short 0x0000,0x5bea,0x3aeb,0x624e,0x3b6b,0x72cf,0x12cf,0x6b4e
    .short 0x5bed,0x7497,0x2b24,0x5aed,0x7249,0x5bfd,0x5ffd,0x2b6a
    .short 0x12eb,0x6f6a,0x5aeb,0x388e,0x2497,0x7b6d,0x2b6d,0x5fed
    .short 0x5aad,0x24ad,0x72a7
.Llabels: .asciz "MODE","THEME","MATERIAL","TIMER","BRIGHTNESS","AUTO DIM","SAVER","AFTER","PREVIEW","DIAGNOSTICS","ABOUT","SAVE & EXIT"
.Lmode: .asciz "TIMER","FREE PLAY"
.Lthemes: .asciz "SAHARA","ARCTIC","VOLCANO","CYBERPUNK","COSMIC","RADIOACTIVE"
.Lmaterials: .asciz "SAND","WATER","OIL","MERCURY","BALLS","ZERO G","SNOW"
.Ltimes: .asciz "00:30","01:00","03:00","05:00","10:00","15:00"
.Lbrightness: .asciz "10%","20%","30%","40%","50%","60%","70%","80%","90%","100%"
.Ldimming: .asciz "OFF","ON"
.Lsavers: .asciz "GLYPHS","CUBE","STARFIELD","PLASMA","FIRE","LAVA LAMP","LIFE"
.Ltimeout: .asciz "OFF","15 SEC","30 SEC","1 MIN","2 MIN","5 MIN"
.Lsettings: .asciz "SETTINGS"
.Ldiag: .asciz "SYSTEM"
.Labout: .asciz "ABOUT"
.Larrow: .asciz ">"
.Lnav: .asciz "TILT OR DOUBLE TAP"
.Lselect: .asciz "TAP TO SELECT"
.Lexit: .asciz "HOLD TO EXIT"
.Lreturn: .asciz "TAP TO GO BACK"
.Lrender: .asciz "FPS"
.Lgrains: .asciz "PARTICLES"
.Lcore0: .asciz "CPU 0"
.Lcore1: .asciz "CPU 1"
.Lacc: .asciz "MOTION / MG"
.Laxis: .asciz "X","Y","Z"
.Lhardware: .asciz "MEMORY & POWER"
.Lram: .asciz "SRAM KIB"
.Lps: .asciz "PSRAM"
.Lactive: .asciz "8 MIB"
.Lnone: .asciz "--"
.Lbat: .asciz "BATTERY"
.Ltitle: .asciz "HOURGLASM"
.Lver: .asciz "V0.5"
.Lauthor: .asciz "THE LAST OUTPOST"
.Lcompany: .asciz "WORKSHOP"
.Lcpu: .asciz "ESP32-S3"
.Lasm: .asciz "PURE XTENSA ASM"
.Lpause: .asciz "PAUSE"
.Lresume: .asciz "RESUME"
.Lmenu: .asciz "MENU"
.Lsleep: .asciz "SLEEP"
.Lclose: .asciz "EXIT"
.Lback: .asciz "BACK"
.Lbars: .asciz "II"

.section .text
.macro begin_ui
    addi    a1, a1, -64
    s32i    a0, a1, 0
    s32i    a12, a1, 4
    s32i    a13, a1, 8
    s32i    a14, a1, 12
    s32i    a15, a1, 16
    movi    a12, state
    movi    a2, 0
    s32i    a2, a1, 20              /* Zero or rotated origin in cells */
    movi    a15, .Laccent
    l32i    a2, a12, PALETTE
    addx2   a15, a2, a15
    l16ui   a15, a15, 0
.endm
.macro end_ui
    l32i    a0, a1, 0
    l32i    a12, a1, 4
    l32i    a13, a1, 8
    l32i    a14, a1, 12
    l32i    a15, a1, 16
    addi    a1, a1, 64
    ret
.endm
.macro label str,x,y,fg,big=0
    movi    a2, \str
    movi    a3, \x
    movi    a4, \y
    movi    a5, \fg
    movi    a6, \big
    call0   .Ltext
.endm
.macro rect x,y,w,h,fg
    movi    a2, \x
    movi    a3, \y
    movi    a4, \w
    movi    a5, \h
    movi    a6, \fg
    call0   .Lbox
.endm

.global ui_draw
.balign 4
ui_draw:
    begin_ui
    /* Compare only visible inputs. The key is lossless for the menu
     * ranges. Screen IDs 1..3 reserve zero for glass or a saver. */
    l32i    a13, a12, SCREEN
    .macro include_field field, shift
        l32i    a2, a12, \field
        slli    a2, a2, \shift
        or      a13, a13, a2
    .endm
    include_field GESTURE, 2
    include_field PALETTE, 4
    l32i    a3, a12, SCREEN
    bnei    a3, 1, 1f
    include_field CURSOR, 7
    include_field MODE, 11
    include_field MATERIAL, 12
    include_field PRESET, 15
    include_field BRIGHT, 18
    include_field AUTO_DIM, 22
    include_field SAVER_ID, 23
    include_field TIMEOUT, 26
1:  l32i    a2, a12, UI_KEY
    beqz    a2, .Lenter
    bne     a2, a13, .Lpaint
    bnei    a3, 2, .Lcached
    /* Sample live diagnostics every six frames. Gestures and page
     * changes are always immediate, including across a frame wrap. */
    l32i    a2, a12, FRAME
    l32i    a4, a12, UI_FRAME
    sub     a2, a2, a4
    bgeui   a2, 6, .Lpaint
.Lcached:
    end_ui
.Lenter:
    /* Stop scanning the second plane before borrowing its last rows.
     * The current simulation is frozen until the user leaves the UI. */
    movi    a2, 0
    call0   lcd_planes
.Lpaint:
    s32i    a13, a1, 28
    movi    a2, menu_pixels
    s32i    a2, a12, CANVAS
    rect 0,0,80,205,BG
    rect 0,0,80,20,SURFACE
    rect 0,19,80,1,LINE
    /* Brand mark */
    movi    a13, 4
1:  movi    a2, 5
    mov     a3, a13
    movi    a4, 9
    movi    a5, 1
    mov     a6, a15
    call0   .Lbox
    addi    a13, a13, 11
    movi    a2, 16
    blt     a13, a2, 1b
    movi    a13, 0
2:  movi    a14, 0
3:  movi    a2, 5
    add     a2, a2, a13
    add     a2, a2, a14
    addi    a3, a13, 5
    movi    a4, 1
    movi    a5, 1
    movi    a6, INK
    call0   .Lbox
    movi    a2, 5
    add     a2, a2, a13
    add     a2, a2, a14
    movi    a3, 14
    sub     a3, a3, a13
    movi    a4, 1
    movi    a5, 1
    mov     a6, a15
    call0   .Lbox
    bnez    a14, 4f
    movi    a14, 8
    slli    a3, a13, 1
    sub     a14, a14, a3
    bnez    a14, 3b
4:  addi    a13, a13, 1
    blti    a13, 5, 2b

    l32i    a2, a12, SCREEN
    beqi    a2, 2, .Lsystem_page
    beqi    a2, 3, .Labout_page
    label .Lsettings,17,5,INK,1
    rect 4,118,72,1,LINE
    movi    a13, 0
    movi    a14, 25
.Litem:
    l32i    a2, a12, CURSOR
    bne     a2, a13, .Lnormal
    movi    a2, 2
    addi    a3, a14, -3
    movi    a4, 76
    movi    a5, 11
    mov     a6, a15
    call0   .Lbox
    movi    a2, BG
    s32i    a2, a1, 32
    s32i    a2, a1, 36
    j       .Lrow
.Lnormal:
    movi    a2, INK
    movi    a3, MUTED
    blti    a13, 8, 1f
    mov     a3, a15
1:  l32i    a4, a12, MODE
    bnez    a4, 2f
    bnei    a13, 2, 3f
    j       4f
2:  bnei    a13, 3, 3f
4:  movi    a2, SOFT
    mov     a3, a2
3:  s32i    a2, a1, 32
    s32i    a3, a1, 36
.Lrow:
    movi    a2, .Llabels
    mov     a3, a13
    call0   .Lpick
    movi    a3, 5
    mov     a4, a14
    l32i    a5, a1, 32
    movi    a6, 0
    call0   .Ltext
    movi    a2, .Larrow
    bgei    a13, 8, .Lvalue
    movi    a2, menu_fields
    addx4   a2, a13, a2
    l8ui    a3, a2, 0
    l8ui    a4, a2, 2
    add     a3, a3, a12
    l32i    a3, a3, 0
    sub     a3, a3, a4
    movi    a2, .Loptions
    addx4   a2, a13, a2
    l32i    a2, a2, 0
    call0   .Lpick
.Lvalue:
    movi    a3, RIGHT
    mov     a4, a14
    l32i    a5, a1, 36
    movi    a6, 0
    call0   .Ltext
    addi    a14, a14, 12
    addi    a13, a13, 1
    bnei    a13, 8, 1f
    addi    a14, a14, 5
1:  blti    a13, MENU_COUNT, .Litem
    rect 0,171,80,34,SURFACE
    label .Lnav,CENTER,176,CYAN
    label .Lselect,CENTER,185,INK
    label .Lexit,CENTER,194,MUTED
    j       .Lpage_done

.Lsystem_page:
    label .Ldiag,19,5,INK,1
    label .Lrender,5,26,MUTED
    l32i    a2, a12, RATE
    movi    a4, 26
    call0   .Lnumber
    label .Lgrains,5,37,MUTED
    l32i    a2, a12, TOTAL
    movi    a4, 37
    call0   .Lnumber
    label .Lcore0,5,49,INK
    l32i    a2, a12, LOAD0
    movi    a4, 49
    call0   .Lpercent
    label .Lcore1,5,62,INK
    l32i    a2, a12, LOAD1
    movi    a4, 62
    call0   .Lpercent
    rect 0,74,80,11,SURFACE
    label .Lacc,5,77,CYAN
    movi    a13, 0
    movi    a14, 89
.Laxes:
    movi    a2, .Laxis
    addx2   a2, a13, a2
    movi    a3, 5
    mov     a4, a14
    movi    a5, MUTED
    movi    a6, 0
    call0   .Ltext
    movi    a2, 13
    addi    a3, a14, 2
    movi    a4, 34
    movi    a5, 1
    movi    a6, LINE
    call0   .Lbox
    addx4   a2, a13, a12
    l32i    a2, a2, AX
    srai    a4, a2, 10
    movi    a3, -17
    max     a4, a4, a3
    movi    a3, 17
    min     a4, a4, a3
    addi    a2, a4, 30
    movi    a3, 30
    min     a2, a2, a3
    abs     a4, a4
    movi    a3, 1
    max     a4, a4, a3
    addi    a3, a14, 1
    movi    a5, 3
    mov     a6, a15
    call0   .Lbox
    addx4   a2, a13, a12
    l32i    a2, a2, AX
    movi    a3, 1000
    mull    a2, a2, a3
    srai    a2, a2, 14
    mov     a4, a14
    call0   .Lnumber
    addi    a14, a14, 11
    addi    a13, a13, 1
    blti    a13, 3, .Laxes
    rect 0,123,80,11,SURFACE
    label .Lhardware,5,126,CYAN
    label .Lram,5,139,MUTED
    movi    a2, _sram_kib
    movi    a4, 139
    call0   .Lnumber
    label .Lps,5,150,MUTED
    movi    a2, psram_status
    l32i    a2, a2, 0
    movi    a3, .Lactive
    movi    a4, .Lnone
    movnez  a4, a3, a2
    mov     a2, a4
    movi    a3, RIGHT
    movi    a4, 150
    movi    a5, INK
    movi    a6, 0
    call0   .Ltext
    label .Lbat,5,161,MUTED
    movi    a3, RIGHT
    movi    a4, 161
    call0   .Lvolts
    j       .Lback_bar

.Labout_page:
    label .Labout,19,5,INK,1
    label .Ltitle,CENTER,32,INK,1
    label .Lver,CENTER,48,CYAN
    /* A miniature glass and a falling stream. */
    movi    a13, 0
1:  addi    a2, a13, 25
    addi    a3, a13, 62
    movi    a4, 30
    slli    a5, a13, 1
    sub     a4, a4, a5
    movi    a5, 1
    mov     a6, a15
    call0   .Lbox
    addi    a2, a13, 25
    movi    a3, 94
    sub     a3, a3, a13
    movi    a4, 30
    slli    a5, a13, 1
    sub     a4, a4, a5
    movi    a5, 1
    movi    a6, MUTED
    call0   .Lbox
    addi    a13, a13, 1
    movi    a2, 15
    blt     a13, a2, 1b
    rect 22,59,36,2,INK
    rect 22,96,36,2,INK
    rect 39,77,2,15,GOLD
    label .Lauthor,CENTER,111,INK
    label .Lcompany,CENTER,120,INK
    rect 10,134,60,1,LINE
    label .Lcpu,CENTER,145,CYAN
    label .Lasm,CENTER,155,MUTED
.Lback_bar:
    rect 0,177,80,28,SURFACE
    label .Lreturn,CENTER,188,CYAN
.Lpage_done:
    call0   gesture_draw
    l32i    a2, a1, 28
    s32i    a2, a12, UI_KEY
    l32i    a2, a12, FRAME
    s32i    a2, a12, UI_FRAME
    movi    a2, 1
    s32i    a2, a12, UI_READY
    end_ui

.global free_hud
.balign 4
free_hud:
    begin_ui
    rect 0,0,80,12,SURFACE
    rect 0,193,80,12,SURFACE
    rect 0,11,80,1,LINE
    rect 0,193,80,1,LINE
    l32i    a2, a12, HUD_FLIP
    beqz    a2, 1f
    movi    a2, CELLS-1
    s32i    a2, a1, 20
1:  movi    a2, .Lmaterials
    l32i    a3, a12, MATERIAL
    call0   .Lpick
    movi    a3, CENTER
    movi    a4, 3
    mov     a5, a15
    movi    a6, 0
    call0   .Ltext
    l32i    a2, a12, PAUSED
    beqz    a2, 2f
    label .Lbars,6,3,INK
    label .Lbars,RIGHT,3,INK
2:  movi    a2, .Lthemes
    l32i    a3, a12, PALETTE
    call0   .Lpick
    movi    a3, CENTER
    movi    a4, 197
    movi    a5, INK
    movi    a6, 0
    call0   .Ltext
    end_ui

.global gesture_draw
.balign 4
gesture_draw:
    movi    a2, state
    l32i    a2, a2, GESTURE
    bnez    a2, 1f
    ret
1:  begin_ui
    l32i    a13, a12, GESTURE
    movi    a14, .Lsleep
    beqi    a13, 3, .Ltag
    l32i    a2, a12, SCREEN
    movi    a14, .Lclose
    beqi    a2, 1, .Ltag
    movi    a14, .Lback
    bnez    a2, .Ltag
    movi    a14, .Lmenu
    beqi    a13, 2, .Ltag
    movi    a14, .Lpause
    l32i    a2, a12, PAUSED
    beqz    a2, .Ltag
    movi    a14, .Lresume
.Ltag:
    movi    a2, 0
    movi    a3, 0
    movi    a4, 80
    movi    a5, 12
    mov     a6, a15
    call0   .Lbox
    l32i    a2, a12, SCREEN
    bnez    a2, 1f
    l32i    a2, a12, HUD_FLIP
    beqz    a2, 1f
    movi    a2, 12*COLS - 1
    s32i    a2, a1, 20
1:  mov     a2, a14
    movi    a3, CENTER
    movi    a4, 1
    movi    a5, BG
    movi    a6, 1
    call0   .Ltext
    end_ui

/* Select a zero-terminated string by index. */
.balign 4
.Lpick:
    beqz    a3, 2f
1:  l8ui    a4, a2, 0
    addi    a2, a2, 1
    bnez    a4, 1b
    addi    a3, a3, -1
    bnez    a3, 1b
2:  ret

/* Draw a right-aligned decimal at row a4 with an optional suffix.
 * The thirty-two upper stack bytes are local to this rendering pass. */
.balign 4
.Lpercent:
    s32i    a0, a1, 40
    s32i    a4, a1, 44
    movi    a3, 100
    minu    a2, a2, a3
    s32i    a2, a1, 48
    movi    a2, 5
    addi    a3, a4, 7
    movi    a4, 70
    movi    a5, 1
    movi    a6, LINE
    call0   .Lbox
    l32i    a4, a1, 48
    movi    a3, 7
    mull    a4, a4, a3
    movi    a3, 10
    quou    a4, a4, a3
    beqz    a4, 1f
    movi    a2, 5
    l32i    a3, a1, 44
    addi    a3, a3, 7
    movi    a5, 1
    mov     a6, a15
    call0   .Lbox
1:  l32i    a0, a1, 40
    l32i    a2, a1, 48
    l32i    a4, a1, 44
    movi    a6, 37
    j       .Ldec
.balign 4
.Lnumber:
    movi    a6, 0
.Ldec:
    movi    a3, 0
    s8i     a3, a1, 63
    s8i     a6, a1, 62
    addi    a3, a1, 62
    abs     a5, a2
    movi    a6, 10
1:  remu    a7, a5, a6
    quou    a5, a5, a6
    addi    a3, a3, -1
    addi    a7, a7, 48
    s8i     a7, a3, 0
    bnez    a5, 1b
    bgez    a2, 2f
    movi    a7, 45
    addi    a3, a3, -1
    s8i     a7, a3, 0
2:  mov     a2, a3
    movi    a3, RIGHT
    movi    a5, INK
    movi    a6, 0
    j       .Ltext

.balign 4
.Lvolts:
    l32i    a5, a12, BATTERY
    movi    a2, .Lnone
    beqz    a5, 1f
    movi    a6, 10
    addi    a5, a5, 5
    quou    a5, a5, a6
    addi    a2, a1, 56
    .irp pos,3,2,0
        remu    a7, a5, a6
        quou    a5, a5, a6
        addi    a7, a7, 48
        s8i     a7, a2, \pos
    .endr
    movi    a7, 46
    s8i     a7, a2, 1
    movi    a7, 86
    s8i     a7, a2, 4
    movi    a7, 0
    s8i     a7, a2, 5
1:  movi    a5, INK
    movi    a6, 0
    j       .Ltext

/* Fill a2=x, a3=y, a4=width, a5=height with a6=RGB565. */
.balign 4
.Lbox:
    movi    a7, COLS
    mull    a3, a3, a7
    add     a2, a2, a3
    l32i    a3, a12, CANVAS
    movi    a7, menu_pixels
    bne     a3, a7, .Lwide_box
    /* A page only needs one RGB565 value per logical cell. */
    addx2   a2, a2, a3
1:  mov     a8, a2
    mov     a9, a4
2:  s16i    a6, a8, 0
    addi    a8, a8, 2
    addi    a9, a9, -1
    bnez    a9, 2b
    movi    a7, COLS * 2
    add     a2, a2, a7
    addi    a5, a5, -1
    bnez    a5, 1b
    ret
.Lwide_box:
    addx8   a2, a2, a3
    slli    a7, a6, 16
    or      a6, a6, a7
    movi    a7, COLS * 8
1:  mov     a8, a2
    mov     a9, a4
2:  s32i    a6, a8, 0
    s32i    a6, a8, 4
    addi    a8, a8, 8
    addi    a9, a9, -1
    bnez    a9, 2b
    add     a2, a2, a7
    addi    a5, a5, -1
    bnez    a5, 1b
    ret

/* a2 string, a3 x or alignment, a4 y, a5 ink, a6 double size. */
.balign 4
.Ltext:
    bgez    a3, .Lplace
    mov     a7, a2
1:  l8ui    a8, a7, 0
    addi    a7, a7, 1
    bnez    a8, 1b
    sub     a7, a7, a2
    addi    a7, a7, -1
    slli    a7, a7, 2
    beqz    a6, 2f
    slli    a7, a7, 1
2:  beqi    a3, RIGHT, 3f
    srli    a7, a7, 1
    movi    a3, 40
    j       4f
3:  movi    a3, 76
4:  sub     a3, a3, a7
.Lplace:
    movi    a8, COLS
    mull    a4, a4, a8
    add     a3, a3, a4
    movi    a7, 8
    movi    a8, COLS * 8
    l32i    a9, a1, 20
    beqz    a9, 1f
    sub     a3, a9, a3
    neg     a7, a7
    neg     a8, a8
1:  l32i    a11, a12, CANVAS
    movi    a9, menu_pixels
    bne     a11, a9, 2f
    movi    a7, 2
    movi    a8, COLS * 2
    addx2   a11, a3, a11
    j       3f
2:  addx8   a11, a3, a11
3:
    slli    a3, a5, 16
    or      a5, a5, a3
    movi    a3, .Lfont - 64
.Lcharacter:
    l8ui    a4, a2, 0
    beqz    a4, .Ltext_done
    addi    a2, a2, 1
    addx2   a4, a4, a3
    l16ui   a4, a4, 0
    mov     a10, a11
    s32i    a2, a1, 24
    movi    a9, 5
.Lglyph_row:
    movi    a2, 3
.Lbit:
    bbci    a4, 0, .Lskip
    bnei    a7, 2, .Lwide_glyph
    s16i    a5, a10, 0
    beqz    a6, .Lskip
    s16i    a5, a10, 2
    s16i    a5, a10, COLS * 2
    s16i    a5, a10, COLS * 2 + 2
    j       .Lskip
.Lwide_glyph:
    s32i    a5, a10, 0
    s32i    a5, a10, 4
    beqz    a6, .Lskip
    /* Double-size is used only on upright pages and gesture banners. */
    add     a3, a10, a7
    s32i    a5, a3, 0
    s32i    a5, a3, 4
    add     a3, a3, a8
    s32i    a5, a3, 0
    s32i    a5, a3, 4
    sub     a3, a3, a7
    s32i    a5, a3, 0
    s32i    a5, a3, 4
.Lskip:
    srli    a4, a4, 1
    add     a10, a10, a7
    beqz    a6, 1f
    add     a10, a10, a7
1:  addi    a2, a2, -1
    bnez    a2, .Lbit
    addx2   a3, a7, a7
    sub     a3, a8, a3
    add     a10, a10, a3
    beqz    a6, 1f
    add     a10, a10, a3
1:  addi    a9, a9, -1
    bnez    a9, .Lglyph_row
    addx4   a11, a7, a11
    beqz    a6, 1f
    addx4   a11, a7, a11
1:  movi    a3, .Lfont - 64
    l32i    a2, a1, 24
    j       .Lcharacter
.Ltext_done:
    ret
