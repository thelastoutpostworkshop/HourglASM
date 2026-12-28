/* ESP32-S3 / Waveshare ESP32-S3-LCD-3.16.  call0 ABI.
 * GPIO4 is ADC1 channel 3, fed by VBAT through R9/R11 (200k/200k)
 * and C9 (100nF).  The charger can drive VBAT even with no cell.
 *
 * ESP-IDF v5.5.1 references: soc/esp32s3/register/soc/{sens,rtc_io}_reg.h,
 * hal/esp32s3/include/hal/{adc,sar_ctrl}_ll.h, efuse/esp32s3/
 * esp_efuse_rtc_calib.c and esp_adc/esp32s3/curve_fitting_coefficients.c.
 * No library, ROM functions or writes to eFuse are used.
 */
.equ GPIO,         0x60004000
.equ RTC_IO,       0x60008400
.equ SENS,         0x60008800
.equ SYSTEM,       0x600c0000
.equ SYS_PART1,    0x6000705c          /* read-only eFuse block 2 mirror */
.equ ANA,          0x6000e000
.equ ADC_START,    (1<<31) | (1<<22) | (1<<18)
.equ ADC_POWER,    3<<29
.equ DISPLAY_CLK,  (1<<8) | (1<<6)
.equ GPIO_PRO_MAP, 0x600c2040
.equ BOOT_IRQ,     24                  /* level-sensitive, Xtensa level 4 */

.section .bss
.balign 4
.Lreference: .space 4                  /* ADC1 raw code at 850 mV, or 0 */

.section .rodata
/* Twice the ADC1 attenuation-3 curve error, nearest 128 mV of *battery*
 * voltage starting at 2048 mV. Monotonic interpolation between points. */
.Lerror:
    .byte 17,21,26,30,35,39,43,47,51,54,58,62,66,70,74,78,83,89,95,102,110

.section .text
/* Access the S3's internal analog master. Enabling ANA_CONFIG2 bit 16
 * selects master 0 for block 0x69. Supply the full command in a2.
 * Bits 26/24/25 = transfer/write/busy. Return byte in a2, -1 on timeout. */
.balign 4
.Lanalog:
    movi    a3, ANA
    movi    a4, 4096
1:  l32i    a5, a3, 0
    bbci    a5, 25, 2f
    addi    a4, a4, -1
    bnez    a4, 1b
    j       4f
2:  s32i    a2, a3, 0
    memw
    movi    a4, 4096
3:  l32i    a5, a3, 0
    bbci    a5, 25, 5f
    addi    a4, a4, -1
    bnez    a4, 3b
4:  movi    a2, -1
    ret
5:  l32i    a2, a3, 0
    extui   a2, a2, 16, 8
    ret

/* Set one ADC trim field without disturbing unrelated bits and verify
 * readback. Preserve a6..a11. a7 holds the desired field, pre-shifted. */
.macro trim reg, mask
    movi    a2, (1<<26) | (\reg<<8) | 0x69
    call0   .Lanalog
    bltz    a2, .Ltrim_done
    movi    a3, (0xff ^ \mask)
    and     a2, a2, a3
    or      a6, a2, a7
    slli    a2, a6, 16
    movi    a3, (1<<26) | (1<<24) | (\reg<<8) | 0x69
    or      a2, a2, a3
    call0   .Lanalog
    bltz    a2, .Ltrim_done
    movi    a2, (1<<26) | (\reg<<8) | 0x69
    call0   .Lanalog
    bne     a2, a6, .Ltrim_done
.endm

.global power_init
.balign 4
power_init:
    addi    a1, a1, -16
    s32i    a0, a1, 0
    movi    a2, .Lreference
    movi    a3, 0
    s32i    a3, a2, 0

    /* Float GPIO4 in both digital and RTC paths. Leave the digital
     * GPIO matrix selected, with both input buffers and pulls off. */
    movi    a2, GPIO
    movi    a3, 1 << 4
    s32i    a3, a2, 0x28
    movi    a2, 0x60009014
    movi    a3, 0x1800
    s32i    a3, a2, 0
    movi    a2, SENS
    l32i    a3, a2, 0x104
    movi    a4, (1<<31) | (1<<30)
    or      a3, a3, a4
    s32i    a3, a2, 0x104
    memw
    movi    a3, RTC_IO
    movi    a4, 1 << (10 + 4)
    s32i    a4, a3, 0x14
    movi    a4, 2<<29
    s32i    a4, a3, 0x94
    memw

    /* Select ADC1's RTC controller for CPU-triggered one-shots. */
    l32i    a3, a2, 0x10
    movi    a4, 0x7fffffff
    and     a3, a3, a4
    s32i    a3, a2, 0x10
    movi    a3, (1<<18) | 1          /* single sample, no inversion */
    s32i    a3, a2, 0
    l32i    a3, a2, 0x14
    movi    a4, 3 << (3*2)           /* 12 dB on channel 3 */
    or      a3, a3, a4
    s32i    a3, a2, 0x14
    memw

    /* Derive attenuation-3 initial code from four packed factory deltas.
     * Block version 1, ADC1 bits 149:156, 157:162, 163:168, 169:174.
     * Voltage trim uses bits 225:232. No uncalibrated percentage fallback. */
    movi    a3, SYS_PART1
    l32i    a4, a3, 16
    extui   a5, a4, 0, 2
    bnei    a5, 1, .Linit_done
    l32i    a5, a3, 20
    extui   a8, a4, 21, 8
    extui   a6, a4, 29, 3
    add     a8, a8, a6
    extui   a6, a5, 0, 3
    slli    a6, a6, 3
    add     a8, a8, a6
    extui   a6, a5, 3, 6
    add     a8, a8, a6
    extui   a6, a5, 9, 6
    add     a8, a8, a6
    movi    a6, 1850 + 90 + 70
    add     a8, a8, a6
    l32i    a9, a3, 28
    extui   a9, a9, 1, 8
    movi    a6, 900
    add     a9, a9, a6

    /* Enable SAR analog access, preserving unrelated analog settings. */
    movi    a3, 0x60008034
    l32i    a4, a3, 0
    movi    a5, 1<<22
    or      a4, a4, a5
    s32i    a4, a3, 0
    movi    a3, ANA
    l32i    a10, a3, 0x44
    l32i    a11, a3, 0x48
    movi    a4, ~(1<<18)
    and     a4, a10, a4
    s32i    a4, a3, 0x44
    movi    a4, 1<<16
    or      a4, a11, a4
    s32i    a4, a3, 0x48
    l32i    a3, a2, 0x3c
    movi    a4, ADC_POWER
    or      a3, a3, a4
    s32i    a3, a2, 0x3c
    memw
    movi    a7, 0x42                 /* DREF = 4, sample cycle = 2 */
    trim    2, 0x77
    extui   a7, a8, 8, 4
    trim    1, 0x0f
    extui   a7, a8, 0, 8
    trim    0, 0xff
    movi    a2, .Lreference
    s32i    a9, a2, 0
.Ltrim_done:
    movi    a3, ANA
    s32i    a10, a3, 0x44
    s32i    a11, a3, 0x48
    memw
    call0   .Ladc_idle
    movi    a2, 50                   /* 5 x the divider's 10 ms RC time */
    call0   delay_ms
.Linit_done:
    l32i    a0, a1, 0
    addi    a1, a1, 16
    ret

/* Restore FSM power management between conversions. Keep a2 intact. */
.balign 4
.Ladc_idle:
    movi    a3, SENS
    movi    a4, 0
    s32i    a4, a3, 0x0c
    l32i    a4, a3, 0x3c
    movi    a5, ~ADC_POWER
    and     a4, a4, a5
    s32i    a4, a3, 0x3c
    memw
    ret

.global battery_read
.balign 4
battery_read:
    movi    a3, .Lreference
    l32i    a11, a3, 0
    movi    a2, 0
    beqz    a11, .Lunknown
    movi    a3, SENS
    l32i    a4, a3, 0x3c
    movi    a5, ADC_POWER
    or      a4, a4, a5
    s32i    a4, a3, 0x3c
    memw
    movi    a4, 2048                 /* settle the analog supply */
1:  addi    a4, a4, -1
    bnez    a4, 1b

    movi    a4, ADC_START
    movi    a5, ADC_START | (1<<17)
    movi    a6, 17                   /* discard the first, average 16 */
    movi    a7, 4095                 /* minimum */
    movi    a8, 0                    /* maximum */
.Lsample:
    movi    a9, 4096
1:  l32i    a10, a3, 0x40
    extui   a10, a10, 22, 8
    beqz    a10, 2f
    addi    a9, a9, -1
    bnez    a9, 1b
    j       .Lunknown
2:  s32i    a4, a3, 0x0c
    memw
    s32i    a5, a3, 0x0c
    memw
    movi    a9, 4096
3:  l32i    a10, a3, 0x0c
    bbsi    a10, 16, 4f
    addi    a9, a9, -1
    bnez    a9, 3b
    j       .Lunknown
4:  addi    a6, a6, -1
    beqi    a6, 16, .Lsample
    extui   a10, a10, 0, 12
    min     a7, a7, a10
    max     a8, a8, a10
    add     a2, a2, a10
    bnez    a6, .Lsample
    sub     a8, a8, a7
    movi    a7, 100
    bltu    a7, a8, .Lunknown

    /* VBAT = sum * 2 * 850 / (16 * reference), rounded. */
    movi    a4, 1700
    mull    a2, a2, a4
    slli    a4, a11, 3
    add     a2, a2, a4
    slli    a4, a4, 1
    quou    a2, a2, a4
    movi    a4, 2048
    bltu    a2, a4, .Lunknown
    movi    a5, 4608
    bgeu    a2, a5, .Lunknown
    sub     a4, a2, a4
    srli    a4, a4, 7
    movi    a5, .Lerror
    add     a4, a4, a5
    l8ui    a5, a4, 0
    l8ui    a6, a4, 1
    sub     a6, a6, a5
    extui   a7, a2, 0, 7
    mull    a6, a6, a7
    addi    a6, a6, 64
    srli    a6, a6, 7
    sub     a2, a2, a5
    sub     a2, a2, a6
    movi    a4, 2400
    bltu    a2, a4, .Lunknown
    movi    a4, 4400
    bgeu    a4, a2, .Ladc_idle
.Lunknown:
    movi    a2, 0
    j       .Ladc_idle

/* A temporary, 1 KiB-aligned vector table belongs to CPU0 only while
 * WAITI is armed. Interrupt 24 is the sole enabled interrupt. Mask it
 * before RFI to avoid retriggering while BOOT is held. a8 is reserved
 * by the caller throughout the interruptible interval. */
.section .text.boot_wake, "ax", @progbits
.balign 1024
.Lvectors:
    .space 0x200
.Llevel4:
    movi    a8, 0
    wsr.intenable a8
    rsync
    rfi     4

.section .text
.global power_sleep
.balign 4
power_sleep:
    /* Enter after render_wait and release of the sleep gesture. CPU1
     * is parked before either the DMA or the panel is taken offline. */
    addi    a1, a1, -16
    s32i    a0, a1, 0
    call0   cores_park
    movi    a2, GPIO
    movi    a3, 1<<6
    s32i    a3, a2, 0x08            /* BL_PWM high = minimum brightness */
    movi    a3, 1<<16
    s32i    a3, a2, 0x0c            /* LCD_RST low puts panel in reset */
    memw
    movi    a2, SYSTEM
    movi    a3, DISPLAY_CLK
    l32i    a4, a2, 0x24
    or      a4, a4, a3
    s32i    a4, a2, 0x24            /* stop LCD_CAM + GDMA */
    memw
    l32i    a4, a2, 0x1c
    movi    a3, ~DISPLAY_CLK
    and     a4, a4, a3
    s32i    a4, a2, 0x1c
    memw
    movi    a2, 30
    call0   delay_ms

    /* No deep sleep reset or flash restart. WAITI gates CPU0 execution
     * while RAM, USB, RTC and peripheral clocks remain available. */
    movi    a2, GPIO
    movi    a3, GPIO_PRO_MAP
    l32i    a4, a2, 0x74
    l32i    a5, a3, 0
    rsr.vecbase   a6
    rsr.intenable a7
    movi    a8, .Lvectors
    wsr.vecbase a8
    rsync
    movi    a8, BOOT_IRQ
    s32i    a8, a3, 0
    movi    a8, 1
    s32i    a8, a2, 0x4c            /* clear any stale GPIO0 status */
    movi    a8, (1<<13) | (4<<7) | 4
    s32i    a8, a2, 0x74            /* PRO CPU, low level, open drain */
    memw
    movi    a8, 1<<BOOT_IRQ
    wsr.intenable a8
    rsync
    waiti   3
    rsil    a8, 15
    s32i    a4, a2, 0x74
    memw
    movi    a8, 1
    s32i    a8, a2, 0x4c
    s32i    a5, a3, 0
    memw
    wsr.vecbase a6
    wsr.intenable a7
    rsync

    /* Do not let the wake press interfere with ST7701 chip select.
     * Wait for the physical button to be released and debounced. */
.Lrelease:
    movi    a2, GPIO
1:  l32i    a3, a2, 0x3c
    bbci    a3, 0, 1b
    movi    a2, 25
    call0   delay_ms
    movi    a2, GPIO
    l32i    a3, a2, 0x3c
    bbci    a3, 0, .Lrelease
    call0   panel_init
    call0   lcd_start
    movi    a2, 70
    call0   delay_ms
    call0   backlight_on
    call0   cores_resume
    l32i    a0, a1, 0
    addi    a1, a1, 16
    ret
