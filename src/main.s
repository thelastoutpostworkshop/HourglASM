/* The ROM loads these same IRAM and DRAM segments from USB or flash.
 * call0 ABI: a1 stack, a2..a11 scratch, a12..a15 callee-saved. */
.include "layout.inc"
.section .text
.global _start
.balign 4
_start:
    movi    a2, 15
    wsr.ps  a2
    rsync
    movi    a1, _stack_top - 16
    /* Take over from the ROM's flash boot timeout. These volatile RTC
     * settings are already applied by esptool during a USB download. */
    movi    a2, 0x60008000
    movi    a3, 0x50d83aa1
    movi    a4, 0
    s32i    a3, a2, 0xb0
    memw
    s32i    a4, a2, 0x98
    memw
    s32i    a4, a2, 0xb0
    movi    a3, 0x8f1d312a
    s32i    a3, a2, 0xb8
    memw
    l32i    a3, a2, 0xb4
    movi    a5, 1 << 31
    or      a3, a3, a5
    s32i    a3, a2, 0xb4
    memw
    s32i    a4, a2, 0xb8
    memw

    /* TG0 has its own flash-boot timeout, independent of RTC WDT.
     * The ROM already loaded both segments. Clear just FLASHBOOT_MOD_EN
     * and restore write protection, as in IDF bootloader_config_wdt. */
    movi    a2, 0x6001f000
    movi    a3, 0x50d83aa1
    s32i    a3, a2, 0x64
    memw
    l32i    a3, a2, 0x48
    movi    a5, ~(1 << 14)
    and     a3, a3, a5
    s32i    a3, a2, 0x48
    memw
    s32i    a4, a2, 0x64
    memw
    movi    a2, _bss_start
    movi    a3, _bss_end
.Lclear:
    s32i    a4, a2, 0
    addi    a2, a2, 4
    bltu    a2, a3, .Lclear
    movi    a12, state
    call0   preferences_init
    s32i    a2, a12, SAVED
    call0   cpu_fast
    s32i    a2, a12, FAST
    call0   boot_trace
    call0   psram_init
    call0   panel_init
    call0   imu_init
    s32i    a2, a12, IMU_ID
    call0   power_init
    call0   battery_read
    s32i    a2, a12, BATTERY
    call0   cores_init
    movi    a2, COLS
    s32i    a2, a12, ORIENT
    call0   new_run
    call0   render_submit
    call0   render_wait
    call0   lcd_start
    call0   present
    movi    a2, 70
    call0   delay_ms
    call0   apply_brightness
.ifdef CHECK
    call0   run_checks
    mov     a13, a2
.Lchecks:
    mov     a2, a13
    call0   report_check
    movi    a2, 400
    call0   delay_ms
    j       .Lchecks
.endif
    call0   timer_reset
    call0   ticks
    s32i    a2, a12, LAST_IDLE
.Lloop:
    rsr.ccount a2
    s32i    a2, a1, 4
    call0   ticks
    mov     a15, a2
    call0   controls
    call0   ticks
    call0   timer_update
    l32i    a2, a12, SCREEN
    bnez    a2, .Lrender
    l32i    a2, a12, PAUSED
    bnez    a2, .Lrender
    call0   motion
    l32i    a2, a12, MODE
    beqz    a2, 1f
    call0   fine_step
    s32i    a2, a12, CHANGED
    j       .Lrender
1:  l32i    a2, a12, SHAKE
    beqz    a2, .Lfall
    addi    a2, a2, -1
    s32i    a2, a12, SHAKE
    call0   scatter
.Lfall:
    l32i    a2, a12, FLOW
    l32i    a3, a12, LEAN
    call0   sand_step
    s32i    a2, a12, CHANGED
    /* The 30 s preset occasionally needs a second pair of grains when
     * a frame runs long. Bound the catch-up work to one extra sweep. */
    l32i    a2, a12, TARGET
    l32i    a3, a12, RELEASED
    sub     a2, a2, a3
    blti    a2, 2, .Lrender
    l32i    a2, a12, FLOW
    abs     a3, a2
    beqi    a3, 1, .Lrender
    movi    a3, 0
    call0   sand_step
    l32i    a3, a12, CHANGED
    add     a2, a2, a3
    s32i    a2, a12, CHANGED
.Lrender:
    /* CPU1 owns the framebuffer until the fence. Sample the next
     * accelerometer reading on CPU0 while the current frame is drawn. */
    call0   render_submit
    call0   imu_read
    mov     a13, a2
    mov     a14, a3
    s32i    a4, a1, 0
    rsr.ccount a2
    s32i    a2, a1, 8
    call0   render_wait
    rsr.ccount a2
    l32i    a3, a1, 8
    sub     a2, a2, a3
    s32i    a2, a1, 8
    call0   present
    /* Exclude the LCD scan wait from CPU0 work, like the render fence. */
    l32i    a3, a1, 8
    add     a3, a3, a2
    s32i    a3, a1, 8
    l32i    a4, a1, 0
    /* Use raw motion for waking even while the simulation is frozen. */
    movi    a5, 0
    .macro activity reg, axis
        l32i    a3, a12, \axis
        sub     a3, a3, \reg
        abs     a3, a3
        max     a5, a5, a3
    .endm
    activity a13, AX
    activity a14, AY
    activity a4, AZ
    movi    a3, 1500
    movi    a2, 0
    blt     a5, a3, 1f
    movi    a2, 1
1:  s32i    a2, a12, ACTIVITY
    s32i    a13, a12, AX
    s32i    a14, a12, AY
    s32i    a4, a12, AZ
    l32i    a2, a12, FRAME
    addi    a3, a2, 1
    s32i    a3, a12, FRAME
    extui   a3, a2, 0, 7
    bnez    a3, 1f
    call0   battery_read
    s32i    a2, a12, BATTERY
    l32i    a2, a12, FRAME
    addi    a2, a2, -1
1:  extui   a2, a2, 0, 4
    bnez    a2, .Lwait
    call0   report
.Lwait:
    rsr.ccount a2
    l32i    a3, a1, 4
    sub     a2, a2, a3
    l32i    a3, a1, 8
    sub     a2, a2, a3
    s32i    a2, a12, WORK0
    movi    a4, 386 * 900         /* minimum interval = one LCD scan */
1:  call0   ticks
    sub     a2, a2, a15
    bltu    a2, a4, 1b
    /* Useful work per frame, excluding both the render fence and pacing
     * spins. Use a short exponential average so the numbers are readable. */
    movi    a3, 16000000 * 16
    quou    a2, a3, a2
    rsr.ccount a3
    l32i    a4, a1, 4
    sub     a3, a3, a4
    movi    a4, 1600
    quou    a3, a3, a4
    beqz    a3, .Lloop
    .macro average field, filtered
        l32i    a5, a12, \filtered
        addx8   a2, a5, a2
        sub     a2, a2, a5
        addi    a2, a2, 4
        srli    a2, a2, 3
        s32i    a2, a12, \filtered
        addi    a2, a2, 8
        srli    a2, a2, 4
        s32i    a2, a12, \field
    .endm
    average RATE, AVG_FPS
    l32i    a2, a12, WORK0
    quou    a2, a2, a3
    minu    a2, a2, a4
    average LOAD0, AVG0
    l32i    a2, a12, WORK1
    movi    a5, core_status
    l32i    a5, a5, 0
    moveqz  a2, a5, a5
    quou    a2, a2, a3
    minu    a2, a2, a4
    average LOAD1, AVG1
    j       .Lloop

/* Only CPU0 publishes pages, after render_wait. Return time waiting
 * for the scan in CPU cycles. DMA always reads internal SRAM. */
.global present
.balign 4
present:
    movi    a3, state
    movi    a2, 0
    l32i    a4, a3, SCREEN
    beqi    a4, 4, 1f
    beqz    a4, 2f
    l32i    a4, a3, UI_READY
    bnez    a4, 3f
    ret
3:  s32i    a2, a3, UI_READY
    j       lcd_page
2:  l32i    a4, a3, HIRES
    beqz    a4, 1f
    movi    a3, psram_status
    l32i    a2, a3, 0
1:  j       lcd_planes

/* SYSTIMER unit 0, 16 ticks/us on ESP32-S3. Unsigned subtraction wraps. */
.global ticks
.align 4
ticks:
    movi    a3, 0x60023000
    movi    a2, (1 << 30)
    s32i    a2, a3, 4
    memw
1:  l32i    a2, a3, 4
    bbci    a2, 29, 1b
    l32i    a2, a3, 0x44
    ret

.global delay_ms
.align 4
delay_ms:
    movi    a4, 16000
    mull    a4, a2, a4
    mov     a6, a0
    call0   ticks
    mov     a5, a2
1:  call0   ticks
    sub     a2, a2, a5
    bltu    a2, a4, 1b
    mov     a0, a6
    ret

.section .bss
.align 4
.global state
state: .space STATE_SIZE
