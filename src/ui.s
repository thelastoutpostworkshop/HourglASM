/* Variable-width lettering on an indexed page or an RGB565 overlay. */
.include "layout.inc"
.equ BG,        0
.equ SURFACE,   1
.equ LINE,      2
.equ INK,       3
.equ MUTED,     4
.equ SOFT,      5
.equ CYAN,      6
.equ GOLD,      7
.equ ACCENTS,   8
.equ RIGHT,     -1
.equ CENTER,    -2
.equ TRACK,      2

.section .rodata
.balign 4
.Loptions: .long .Lmode,.Lthemes,.Lmaterials,.Ltimes,.Lbrightness,.Ldimming,.Lsavers,.Ltimeout
/* One word per pair of identical RGB565 pixels. Last six are themes. */
.global ui_palette
ui_palette:
    .irp color,0x0864,0x10e7,0x19cb,0xefbf,0x9dfb,0x6372,0x46fe,0xfdc7,0xfdc7,0x778f,0xfc45,0xfc5d,0xce3f,0xbfe4
        .short \color,\color
    .endr
.include "font.inc"
.Llabels: .asciz "Mode","Theme","Material","Timer","Brightness","Auto dim","Saver","After","Preview","Diagnostics","About","Save & exit"
.Lmode: .asciz "Timer","Free Play"
.Lthemes: .asciz "Sahara","Arctic","Volcano","Cyberpunk","Cosmic","Radioactive"
.Lmaterials: .asciz "Sand","Water","Oil","Mercury","Balls","Zero G","Snow"
.Ltimes: .asciz "00:30","01:00","03:00","05:00","10:00","15:00"
.Lbrightness: .asciz "10%","20%","30%","40%","50%","60%","70%","80%","90%","100%"
.Ldimming: .asciz "Off","On"
.Lsavers: .asciz "Digital Rain","Cube","Starfield","Plasma","Fire","Lava Lamp","Life"
.Ltimeout: .asciz "Off","15 sec","30 sec","1 min","2 min","5 min"
.Lsettings: .asciz "Settings"
.Ldiag: .asciz "System"
.Labout: .asciz "About"
.Larrow: .asciz ">"
.Lnav: .asciz "Tilt or double tap"
.Lselect: .asciz "Tap to select"
.Lexit: .asciz "Hold to exit"
.Lreturn: .asciz "Tap to go back"
.Lrender: .asciz "FPS"
.Lgrains: .asciz "Particles"
.Lcore0: .asciz "CPU 0"
.Lcore1: .asciz "CPU 1"
.Lacc: .asciz "Motion / mg"
.Laxis: .asciz "X","Y","Z"
.Lhardware: .asciz "Memory & power"
.Lram: .asciz "SRAM KiB"
.Lps: .asciz "PSRAM"
.Lactive: .asciz "8 MiB"
.Lnone: .asciz "--"
.Lbat: .asciz "Battery"
.Ltitle: .asciz "HourglASM"
.Lver: .asciz "v0.5"
.Lauthor: .asciz "The Last Outpost"
.Lcompany: .asciz "Workshop"
.Lcpu: .asciz "ESP32-S3"
.Lasm: .asciz "Pure Xtensa ASM"
.Lpause: .asciz "Pause"
.Lresume: .asciz "Resume"
.Lmenu: .asciz "Menu"
.Lsleep: .asciz "Sleep"
.Lclose: .asciz "Exit"
.Lback: .asciz "Back"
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
    l32i    a15, a12, PALETTE
    addi    a15, a15, ACCENTS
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
    movi    a2, page_pixels
    s32i    a2, a12, CANVAS
    rect 0,0,80,205,BG
    rect 0,0,80,22,SURFACE
    rect 0,21,80,1,LINE
    /* Brand mark */
    movi    a13, 5
1:  movi    a2, 5
    mov     a3, a13
    movi    a4, 9
    movi    a5, 1
    mov     a6, a15
    call0   .Lbox
    addi    a13, a13, 11
    movi    a2, 17
    blt     a13, a2, 1b
    movi    a13, 0
2:  movi    a14, 0
3:  movi    a2, 5
    add     a2, a2, a13
    add     a2, a2, a14
    addi    a3, a13, 6
    movi    a4, 1
    movi    a5, 1
    movi    a6, INK
    call0   .Lbox
    movi    a2, 5
    add     a2, a2, a13
    add     a2, a2, a14
    movi    a3, 15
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
    label .Lsettings,18,2,INK,1
    rect 4,118,72,1,LINE
    movi    a13, 0
    movi    a14, 24
.Litem:
    l32i    a2, a12, CURSOR
    bne     a2, a13, .Lnormal
    movi    a2, 2
    addi    a3, a14, -1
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
    addi    a14, a14, 4
1:  blti    a13, MENU_COUNT, .Litem
    rect 0,171,80,34,SURFACE
    label .Lnav,CENTER,173,CYAN
    label .Lselect,CENTER,184,INK
    label .Lexit,CENTER,195,MUTED
    j       .Lpage_done

.Lsystem_page:
    label .Ldiag,18,2,INK,1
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
    label .Lacc,5,75,CYAN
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
    addi    a3, a14, 3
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
    addi    a3, a14, 2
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
    label .Lhardware,5,124,CYAN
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
    label .Labout,18,4,INK,1
    label .Ltitle,CENTER,28,INK,1
    label .Lver,CENTER,49,CYAN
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
    label .Lcompany,CENTER,122,INK
    rect 10,134,60,1,LINE
    label .Lcpu,CENTER,145,CYAN
    label .Lasm,CENTER,155,MUTED
.Lback_bar:
    rect 0,177,80,28,SURFACE
    label .Lreturn,CENTER,187,CYAN
.Lpage_done:
    call0   gesture_draw
    l32i    a2, a1, 28
    s32i    a2, a12, UI_KEY
    l32i    a2, a12, FRAME
    s32i    a2, a12, UI_FRAME
    movi    a2, ui_palette
    s32i    a2, a12, PAGE_PALETTE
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
    movi    a4, 2
    mov     a5, a15
    movi    a6, 0
    call0   .Ltext
    l32i    a2, a12, PAUSED
    beqz    a2, 2f
    label .Lbars,6,2,INK
    label .Lbars,RIGHT,2,INK
2:  call0   .Ltheme_name
    end_ui

/* The timer also shows the theme when it has no voltage reading. */
.global theme_hud
.balign 4
theme_hud:
    begin_ui
    l32i    a2, a12, HUD_FLIP
    beqz    a2, 1f
    movi    a2, CELLS-1
    s32i    a2, a1, 20
1:  call0   .Ltheme_name
    end_ui

.balign 4
.Ltheme_name:
    s32i    a0, a1, 24
    movi    a2, .Lthemes
    l32i    a3, a12, PALETTE
    call0   .Lpick
    movi    a3, CENTER
    movi    a4, 196
    movi    a5, INK
    movi    a6, 0
    l32i    a0, a1, 24
    j       .Ltext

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
    l32i    a7, a12, CANVAS
    movi    a8, page_pixels
    bne     a7, a8, 2f
    movi    a5, 21
2:  mov     a6, a15
    call0   .Lbox
    l32i    a2, a12, SCREEN
    bnez    a2, 1f
    l32i    a2, a12, HUD_FLIP
    beqz    a2, 1f
    movi    a2, 12*COLS - 1
    s32i    a2, a1, 20
1:  mov     a2, a14
    movi    a3, CENTER
    movi    a4, 2
    movi    a5, BG
    movi    a6, 0
    l32i    a7, a12, CANVAS
    movi    a8, page_pixels
    bne     a7, a8, 2f
    movi    a4, 7
2:  call0   .Ltext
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
    addi    a3, a4, 8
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
    addi    a3, a3, 8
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

/* Fill a2=x, a3=y, a4=width, a5=height with a6=palette index. */
.balign 4
.Lbox:
    movi    a7, COLS
    mull    a3, a3, a7
    add     a2, a2, a3
    l32i    a3, a12, CANVAS
    movi    a7, page_pixels
    bne     a3, a7, .Lwide_box
    /* Fill two adjacent indexed dots at a time. */
    slli    a7, a6, 8
    or      a6, a7, a6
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
    movi    a7, ui_palette
    addx4   a7, a6, a7
    l32i    a6, a7, 0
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

/* a2 string, a3 x in 4-pixel cells or alignment, a4 y, a5 ink,
 * a6 double size (page titles only). Measure and draw in 2-pixel dots.
 * Rotated overlays reverse both strides, including the two dots in a cell. */
.balign 4
.Ltext:
    l32i    a11, a12, CANVAS
    l32i    a9, a1, 20
    addi    a1, a1, -16
    s32i    a12, a1, 0
    s32i    a13, a1, 4
    s32i    a14, a1, 8
    s32i    a15, a1, 12
    movi    a12, ui_font - 32 * 8
    bltz    a3, .Lmeasure
    slli    a3, a3, 1
    j       .Lplace
.Lmeasure:
    mov     a7, a2
    movi    a10, -TRACK
1:  l8ui    a8, a7, 0
    beqz    a8, 2f
    addx8   a8, a8, a12
    l8ui    a8, a8, 0
    extui   a8, a8, 0, 4
    add     a10, a10, a8
    addi    a10, a10, TRACK
    addi    a7, a7, 1
    j       1b
2:  beqz    a6, 3f
    slli    a10, a10, 1
3:  beqi    a3, RIGHT, 4f
    movi    a3, COLS * 2
    sub     a3, a3, a10
    srli    a3, a3, 1
    j       .Lplace
4:  movi    a3, (COLS - 5) * 2
    sub     a3, a3, a10
.Lplace:
    movi    a8, COLS * 2
    mull    a4, a4, a8
    add     a3, a3, a4
    movi    a7, page_pixels
    bne     a11, a7, .Loverlay
    add     a11, a11, a3
    addi    a7, a6, 1
    j       .Lstrides
.Loverlay:
    movi    a7, 4
    beqz    a9, 1f
    slli    a9, a9, 1
    addi    a9, a9, 1
    sub     a3, a9, a3
    neg     a7, a7
1:  addx4   a11, a3, a11
    movi    a10, ui_palette
    addx4   a10, a5, a10
    l32i    a5, a10, 0
.Lstrides:
    mull    a8, a8, a7
.Lcharacter:
    l8ui    a4, a2, 0
    beqz    a4, .Ltext_done
    addi    a2, a2, 1
    addx8   a4, a4, a12
    l8ui    a15, a4, 0
    mov     a14, a11
    bbci    a15, 7, 1f
    addx2   a14, a8, a14
1:  extui   a15, a15, 0, 4
    addi    a15, a15, TRACK
    mull    a15, a15, a7
    add     a11, a11, a15
    addi    a13, a4, 7
.Lglyph_row:
    l8ui    a9, a4, 1
    addi    a4, a4, 1
    mov     a10, a14
    add     a14, a14, a8
    beqz    a9, .Lnext_row
.Lbit:
    bbci    a9, 0, .Lskip
    beqi    a7, 1, .Ldot
    beqi    a7, 2, .Ltitle_dot
    s32i    a5, a10, 0
    j       .Lskip
.Ltitle_dot:
    s8i     a5, a10, 1
    s8i     a5, a10, COLS * 2
    s8i     a5, a10, COLS * 2 + 1
.Ldot:
    s8i     a5, a10, 0
.Lskip:
    srli    a9, a9, 1
    add     a10, a10, a7
    bnez    a9, .Lbit
.Lnext_row:
    bne     a4, a13, .Lglyph_row
    j       .Lcharacter
.Ltext_done:
    l32i    a12, a1, 0
    l32i    a13, a1, 4
    l32i    a14, a1, 8
    l32i    a15, a1, 12
    addi    a1, a1, 16
    ret
