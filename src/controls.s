/* BOOT is sampled once per simulation step. The GPIO stays an input.
 * Return events only on release, so a long hold can become sleep without
 * first toggling pause. All comparisons use unsigned timer deltas. */
.include "layout.inc"
.section .bss
.balign 4
.Lkeys: .space 20
.equ SAMPLE,  0
.equ STABLE,  4
.equ DOWN_AT, 8
.equ PENDING, 12
.equ UP_AT,   16

.section .text
.global button_update
.balign 4
/* a2 pressed, a3 SYSTIMER. Return 0 idle, 1 theme, 2 duration, 3 pause,
 * 4 sleep, 5 settings. A sampling transition must persist across two frames. */
button_update:
    movi    a4, .Lkeys
    l32i    a5, a4, SAMPLE
    s32i    a2, a4, SAMPLE
    bne     a5, a2, .Lidle
    l32i    a5, a4, STABLE
    beq     a5, a2, .Lsame
    s32i    a2, a4, STABLE
    beqz    a2, .Lrelease
    s32i    a3, a4, DOWN_AT
    j       .Lidle
.Lrelease:
    l32i    a5, a4, DOWN_AT
    sub     a5, a3, a5
    movi    a6, 700 * TICKS_MS
    bgeu    a5, a6, .Llong
    l32i    a6, a4, PENDING
    bnez    a6, .Ldouble
    movi    a6, 1
    s32i    a6, a4, PENDING
    s32i    a3, a4, UP_AT
    j       .Lidle
.Lsame:
    bnez    a2, .Lidle
    l32i    a6, a4, PENDING
    beqz    a6, .Lidle
    l32i    a5, a4, UP_AT
    sub     a5, a3, a5
    movi    a6, 350 * TICKS_MS
    bltu    a5, a6, .Lidle
    movi    a2, 1
    j       .Lconsume
.Ldouble:
    movi    a2, 2
    j       .Lconsume
.Llong:
    movi    a2, 3
    movi    a6, 1450 * TICKS_MS
    bltu    a5, a6, .Lconsume
    movi    a2, 5
    movi    a6, 2500 * TICKS_MS
    bltu    a5, a6, .Lconsume
    movi    a2, 4
.Lconsume:
    movi    a5, 0
    s32i    a5, a4, PENDING
    ret
.Lidle:
    movi    a2, 0
    ret

.section .rodata
.balign 4
.Lidle_delays: .word 0, 15000, 30000, 60000, 120000, 300000
/* State offset, number of choices, minimum value. Also used by the UI. */
.global menu_fields
menu_fields:
    .byte MODE,2,0,0, PALETTE,6,0,0, MATERIAL,7,0,0, PRESET,6,0,0
    .byte BRIGHT,10,1,0, AUTO_DIM,2,0,0, SAVER_ID,7,0,0, TIMEOUT,6,0,0

.section .text
.global controls, ui_event, apply_brightness, preferences_init
.balign 4
preferences_init:
    movi    a8, state
    movi    a2, 1
    s32i    a2, a8, PRESET
    s32i    a2, a8, AUTO_DIM
    s32i    a2, a8, SAVER_ID
    movi    a2, 8
    s32i    a2, a8, BRIGHT
    movi    a2, 2
    s32i    a2, a8, TIMEOUT
    j       settings_load

.balign 4
apply_brightness:
    movi    a8, state
    movi    a2, 0
    s32i    a2, a8, DIMMED
    l32i    a2, a8, BRIGHT
    movi    a3, 10
    mull    a2, a2, a3
    j       brightness_set

.balign 4
controls:
    addi    a1, a1, -16
    s32i    a0, a1, 0
    s32i    a12, a1, 4
    movi    a12, state
    call0   ticks
    mov     a3, a2
    l32i    a5, a12, LAST_IDLE
    s32i    a3, a12, LAST_IDLE
    sub     a5, a3, a5
    l32i    a6, a12, IDLE_FRAC
    add     a5, a5, a6
    movi    a6, TICKS_MS
    remu    a7, a5, a6
    s32i    a7, a12, IDLE_FRAC
    quou    a5, a5, a6
    l32i    a6, a12, IDLE_MS
    add     a5, a5, a6
    movi    a6, 600000
    minu    a5, a5, a6
    s32i    a5, a12, IDLE_MS
    movi    a2, 0x60004000
    l32i    a2, a2, 0x3c
    extui   a2, a2, 0, 1
    movi    a4, 1
    xor     a2, a2, a4
    s32i    a2, a1, 8
    call0   button_update
    s32i    a2, a1, 12
    movi    a4, .Lkeys
    l32i    a5, a4, STABLE
    movi    a6, 0
    beqz    a5, 1f
    l32i    a3, a12, LAST_IDLE
    l32i    a5, a4, DOWN_AT
    sub     a5, a3, a5
    movi    a7, 700 * TICKS_MS
    bltu    a5, a7, 1f
    movi    a6, 1
    movi    a7, 1450 * TICKS_MS
    bltu    a5, a7, 1f
    movi    a6, 2
    movi    a7, 2500 * TICKS_MS
    bltu    a5, a7, 1f
    movi    a6, 3
1:  s32i    a6, a12, GESTURE
    l32i    a3, a1, 8
    or      a2, a2, a3
    l32i    a3, a12, ACTIVITY
    or      a2, a2, a3
    beqz    a2, .Linactive
    movi    a3, 0
    s32i    a3, a12, IDLE_MS
    l32i    a3, a12, DIMMED
    beqz    a3, 1f
    call0   apply_brightness
1:  l32i    a2, a1, 12
    bnez    a2, .Ldispatch
    l32i    a3, a12, SCREEN
    bnei    a3, 4, .Ldispatch
    l32i    a3, a12, PREVIEW
    bnez    a3, .Ldispatch
    l32i    a3, a12, ACTIVITY
    beqz    a3, .Ldispatch
    movi    a2, 1
    j       .Ldispatch
.Linactive:
    /* Never cover an active countdown. A flat timer can auto-reverse. */
    l32i    a3, a12, SCREEN
    beqi    a3, 4, .Ldim
    bnez    a3, .Ldispatch
    l32i    a4, a12, MODE
    l32i    a5, a12, PAUSED
    or      a4, a4, a5
    l32i    a5, a12, FINISHED
    or      a4, a4, a5
    beqz    a4, .Ldispatch
    l32i    a4, a12, TIMEOUT
    beqz    a4, .Ldim
    movi    a5, .Lidle_delays
    addx4   a4, a4, a5
    l32i    a4, a4, 0
    l32i    a5, a12, IDLE_MS
    bltu    a5, a4, .Ldim
    movi    a4, 4
    s32i    a4, a12, SCREEN
.Ldim:
    l32i    a3, a12, AUTO_DIM
    beqz    a3, .Ldispatch
    l32i    a3, a12, PREVIEW
    bnez    a3, .Ldispatch
    l32i    a3, a12, DIMMED
    bnez    a3, .Ldispatch
    l32i    a3, a12, IDLE_MS
    movi    a4, 12000
    bltu    a3, a4, .Ldispatch
    movi    a3, 1
    s32i    a3, a12, DIMMED
    l32i    a2, a12, BRIGHT
    addx2   a2, a2, a2
    call0   brightness_set
    movi    a2, 0
.Ldispatch:
    call0   ui_event
    l32i    a2, a12, SAVE_DIRTY
    beqz    a2, .Ldone
    l32i    a2, a12, SCREEN
    bnez    a2, .Ldone
    l32i    a2, a12, LAST_IDLE
    l32i    a3, a12, CHANGED_AT
    sub     a2, a2, a3
    movi    a3, 4000 * TICKS_MS
    bltu    a2, a3, .Ldone
    call0   .Lsave
.Ldone:
    l32i    a12, a1, 4
    l32i    a0, a1, 0
    addi    a1, a1, 16
    ret

.balign 4
.Lsave:
    l32i    a2, a12, SAVE_DIRTY
    beqz    a2, 1f
    addi    a1, a1, -16
    s32i    a0, a1, 0
    /* Between frames, neither core is using external memory. */
    call0   settings_save
    s32i    a2, a12, SAVED
    movi    a2, 0
    s32i    a2, a12, SAVE_DIRTY
    l32i    a0, a1, 0
    addi    a1, a1, 16
1:  ret

/* a2 = debounced event, zero samples menu tilt only. */
.balign 4
ui_event:
    addi    a1, a1, -16
    s32i    a0, a1, 0
    s32i    a12, a1, 4
    movi    a12, state
    l32i    a3, a12, SCREEN
    beqi    a2, 4, .Lsleep
    beqz    a3, .Lglass
    beqi    a3, 1, .Lmenu
    beqz    a2, .Ldone
    bnei    a3, 4, .Lopen
    l32i    a3, a12, PREVIEW
    beqz    a3, .Lclose
    j       .Lopen
.Lglass:
    beqz    a2, .Ldone
    beqi    a2, 5, .Lopen
    beqi    a2, 3, .Lpause
    movi    a3, 1
    beqi    a2, 1, .Lchange
    l32i    a4, a12, MODE
    movi    a3, 2
    bnez    a4, .Lchange
    movi    a3, 3
    j       .Lchange
.Lopen:
    movi    a3, 1
    s32i    a3, a12, SCREEN
    s32i    a3, a12, MENU_STATE
    movi    a3, 0
    s32i    a3, a12, PREVIEW
    j       .Lrebase
.Lmenu:
    beqi    a2, 1, .Lselect
    beqi    a2, 2, .Lnext
    bnez    a2, .Lclose
    l32i    a3, a12, AX
    abs     a4, a3
    movi    a5, 2300
    bge     a4, a5, 1f
    movi    a4, 0
    s32i    a4, a12, MENU_STATE
    j       .Ldone
1:  movi    a5, 5600
    blt     a4, a5, .Ldone
    l32i    a5, a12, MENU_STATE
    bnez    a5, .Ldone
    movi    a5, 1
    s32i    a5, a12, MENU_STATE
    bltz    a3, .Lprev
.Lnext:
    movi    a3, 1
    j       .Lcursor
.Lprev:
    movi    a3, MENU_COUNT-1
.Lcursor:
    l32i    a4, a12, CURSOR
    add     a4, a4, a3
    movi    a5, MENU_COUNT
    remu    a4, a4, a5
    s32i    a4, a12, CURSOR
    j       .Ldone
.Lselect:
    l32i    a3, a12, CURSOR
    blti    a3, 8, .Lchange
    beqi    a3, 8, .Lpreview
    addi    a4, a3, -7
    bgei    a4, 4, .Lclose
    s32i    a4, a12, SCREEN
    j       .Ldone
.Lpreview:
    movi    a4, 1
    s32i    a4, a12, PREVIEW
    movi    a4, 4
    s32i    a4, a12, SCREEN
    j       .Ldone
.Lchange:
    movi    a4, menu_fields
    addx4   a4, a3, a4
    l8ui    a5, a4, 0
    l8ui    a6, a4, 1
    l8ui    a7, a4, 2
    add     a5, a5, a12
    l32i    a8, a5, 0
    sub     a8, a8, a7
    addi    a8, a8, 1
    remu    a8, a8, a6
    add     a8, a8, a7
    s32i    a8, a5, 0
    movi    a4, 1
    s32i    a4, a12, SAVE_DIRTY
    l32i    a5, a12, LAST_IDLE
    s32i    a5, a12, CHANGED_AT
    beqi    a3, 4, .Llight
    beqz    a3, .Lrestart
    bnei    a3, 3, .Ldone
    l32i    a5, a12, MODE
    bnez    a5, .Ldone
.Lrestart:
    l32i    a5, a12, SCREEN
    beqz    a5, .Lnew
    s32i    a4, a12, RESTART
    j       .Ldone
.Llight:
    call0   apply_brightness
    j       .Ldone
.Lpause:
    l32i    a3, a12, PAUSED
    movi    a4, 1
    xor     a3, a3, a4
    s32i    a3, a12, PAUSED
    j       .Lrebase
.Lsleep:
    call0   .Lsave
    movi    a2, 0
    call0   brightness_set
    call0   power_sleep
    call0   apply_brightness
    j       .Lrebase
.Lclose:
    call0   .Lsave
    movi    a3, 0
    s32i    a3, a12, SCREEN
    l32i    a4, a12, RESTART
    beqz    a4, .Lrebase
    s32i    a3, a12, RESTART
.Lnew:
    call0   new_run
.Lrebase:
    call0   ticks
    s32i    a2, a12, LAST_TICK
    s32i    a2, a12, LAST_IDLE
    movi    a2, 0
    s32i    a2, a12, IDLE_MS
    j       .Ldone
