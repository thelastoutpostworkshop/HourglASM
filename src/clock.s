/* Select an already powered, calibrated 480 MHz BBPLL at /3 on ESP32-S3.
 * CPU0 only, interrupts masked, CPU1 parked, all code/data in internal RAM.
 * Call once BEFORE psram_init. No voltage, regulator, eFuse, analog trim,
 * USB, SYSTIMER divider, or memory clock register is changed here.
 * Reference: esp_hw_support/port/esp32s3/rtc_clk.c and hal/esp32s3/
 * include/hal/clk_tree_ll.h in ESP-IDF v5.5.1. */
.equ SYSTEM,    0x600c0000
.equ RTC,       0x60008000
.equ ANA,       0x6000e000
.equ SPI0,      0x60003000
.equ SPI1,      0x60002000
.equ SYSTIMER,  0x60023000

/* Read BBPLL fields only. The S3 master-0 routing bit for 0x66 is 14.
 * a4 holds ANA, a5 the saved route. a3 carries the failure reason. */
.macro pll_check reg, mask, want
    movi    a3, 4
    movi    a6, (1<<26) | (\reg<<8) | 0x66
    s32i    a6, a4, 0
    memw
    movi    a7, 4096
1:  l32i    a6, a4, 0
    bbci    a6, 25, 2f
    addi    a7, a7, -1
    bnez    a7, 1b
    j       .Lrestore_route
2:  l32i    a6, a4, 0
    extui   a6, a6, 16, 8
    movi    a3, 0x10000 | (\reg<<8)
    or      a3, a3, a6
    movi    a7, \mask
    and     a6, a6, a7
    movi    a7, \want
    bne     a6, a7, .Lrestore_route
.endm

/* Read a latched SYSTIMER value, retaining the normal 16 ticks/us. */
.macro timestamp dst
    movi    a6, SYSTIMER
    movi    a7, 1<<30
    s32i    a7, a6, 4
    memw
    movi    a7, 4096
1:  l32i    \dst, a6, 4
    bbsi    \dst, 29, 2f
    addi    a7, a7, -1
    bnez    a7, 1b
    j       .Lrollback
2:  l32i    \dst, a6, 0x44
.endm

.section .text
.global cpu_fast
.balign 4
cpu_fast:
    /* a2 = 1 only after successful verification, otherwise 0. a3 is
     * a diagnostic: 1 source, 2 power, 3 PLL, 4 analog bus, 5 MSPI,
     * 6 verification, or 0x1rrdd for an unexpected PLL register byte. */
    movi    a2, 0
    movi    a3, 1
    movi    a8, SYSTEM
    l32i    a9, a8, 0x60
    /* USB boot leaves the XTAL divider at 1, flash boot at 2. */
    extui   a4, a9, 0, 12
    bgeui   a4, 2, .Lreturn
    extui   a4, a9, 12, 7
    movi    a5, 40
    bne     a4, a5, .Lreturn
    l32i    a10, a8, 0x10
    bbci    a10, 2, .Lreturn         /* digital PLL selection must be 480 */

    movi    a3, 2
    movi    a4, RTC
    l32i    a5, a4, 0
    movi    a6, (1<<10) | (1<<8) | (1<<6)
    and     a5, a5, a6
    bnez    a5, .Lreturn
    l32i    a5, a4, 0x1fc
    extui   a5, a5, 13, 6
    bgeui   a5, 2, .Lreturn          /* five or six LDO slaves already on */
    l32i    a5, a4, 0x34
    bbci    a5, 31, .Lreturn         /* PLL analog bus powered */

    /* MSPI at 80 MHz with /2 or slower flash clocks, no active commands.
     * PSRAM initialization will choose its own memory divider afterwards. */
    movi    a3, 5
    movi    a4, SPI0
    l32i    a5, a4, 0xec
    extui   a5, a5, 0, 2
    bnez    a5, .Lreturn
    .irp bus, SPI0, SPI1
        movi    a4, \bus
        l32i    a5, a4, 0
        bnez    a5, .Lreturn
        l32i    a5, a4, 0x14
        bbsi    a5, 31, .Lreturn
        extui   a5, a5, 16, 8
        beqz    a5, .Lreturn
    .endr

    movi    a3, 3
    movi    a4, ANA
    l32i    a5, a4, 0x40
    bbci    a5, 24, .Lreturn         /* BBPLL_CAL_DONE */
    l32i    a5, a4, 0x44
    bbsi    a5, 17, .Lreturn
    movi    a3, 4
    l32i    a5, a4, 0
    bbsi    a5, 25, .Lreturn
    l32i    a5, a4, 0x48
    movi    a6, 1<<14
    or      a6, a6, a5
    s32i    a6, a4, 0x48
    memw
    pll_check 2, 0x0f, 0             /* OC_REF_DIV */
    pll_check 3, 0xff, 8             /* OC_DIV_7_0 */
    pll_check 4, 0x02, 2             /* MODE_HF */
    movi    a3, 0
.Lrestore_route:
    s32i    a5, a4, 0x48
    memw
    bnez    a3, .Lreturn

    /* Configure CPUPERIOD_SEL before enabling SOC_CLK_SEL = PLL.
     * The APB follows at 80 MHz. Timing code uses XTAL and SYSTIMER. */
    movi    a3, 6
    movi    a4, -4
    and     a4, a4, a10
    addi    a4, a4, 1
    s32i    a4, a8, 0x10
    memw
    l32i    a5, a8, 0x10
    bne     a5, a4, .Lrollback
    movi    a4, -1024              /* Restore /1 before selecting PLL. */
    and     a4, a4, a9
    s32i    a4, a8, 0x60
    memw
    movi    a5, 1<<10
    or      a4, a4, a5
    s32i    a4, a8, 0x60
    memw
    rsync
    l32i    a5, a8, 0x60
    extui   a5, a5, 10, 2
    bnei    a5, 1, .Lrollback

    /* 16,000 CPU cycles should be about 1,600 ticks = 100 us.
     * The interval includes a few instructions to take both readings. */
    timestamp a11
    rsr.ccount a4
    movi    a6, 16000
1:  rsr.ccount a5
    sub     a5, a5, a4
    bltu    a5, a6, 1b
    timestamp a4
    sub     a4, a4, a11
    movi    a5, 1500
    bltu    a4, a5, .Lrollback
    movi    a5, 1750
    bltu    a5, a4, .Lrollback
    movi    a2, 1
    movi    a3, 0
    ret
.Lrollback:
    s32i    a9, a8, 0x60
    memw
    rsync
    s32i    a10, a8, 0x10
    memw
    rsync
.Lreturn:
    ret
