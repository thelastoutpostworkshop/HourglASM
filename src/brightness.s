/* Waveshare ESP32-S3-LCD-3.16, GPIO6 feeds the AP3032 feedback divider.
 * Requires panel_init to configure the pad and enable its output. Owns
 * LEDC timer 0 and low-speed channel 0. Other channels are unused here.
 * See ESP-IDF v5.5.1 soc/esp32s3/{register/soc/ledc_reg.h,
 * include/soc/gpio_sig_map.h} and hal/esp32s3/include/hal/ledc_ll.h. */
.equ SYSTEM,     0x600c0000
.equ LEDC,       0x60019000
.equ LEDC_GATE,  1<<11
.equ GPIO,       0x60004000
.equ BL_ROUTE,   0x6000456c
.equ PIN_MASK,   1<<6
.equ GPIO_OEN,   1<<10

.section .text
.global brightness_set
.balign 4
brightness_set:
    /* a2 = requested light output in percent, clamped to 0..100.
     * Positive voltage on BL_PWM reduces the backlight current. */
    movi    a3, SYSTEM
    movi    a4, BL_ROUTE
    movi    a5, GPIO
    movi    a6, PIN_MASK
    movi    a7, 100
    bge     a2, a7, .Lfull
    movi    a8, 0
    bge     a8, a2, .Ldark

    /* R27 + R28 = 40k, R22 = 3.3k, nominal FB = 200 mV.
     * The filtered high-level duty for zero current is about 79.5%.
     * Scale to 815/1024 so low settings remain distinguishable. */
    sub     a2, a7, a2
    movi    a8, 815
    mull    a2, a2, a8
    addi    a2, a2, 50
    quou    a2, a2, a7
    slli    a2, a2, 4                /* DUTY has four fractional bits */

    l32i    a8, a3, 0x18
    movi    a9, LEDC_GATE
    or      a8, a8, a9
    s32i    a8, a3, 0x18
    memw
    l32i    a8, a3, 0x20
    movi    a9, ~LEDC_GATE
    and     a8, a8, a9
    s32i    a8, a3, 0x20
    memw

    /* XTAL / 2 / 1024 = 19.53 kHz. The timer divider has 8 fraction bits.
     * Latch timer and channel settings with their separate PARA_UP bits. */
    movi    a5, LEDC
    movi    a8, (1<<31) | 3
    s32i    a8, a5, 0xd0
    movi    a8, (1<<25) | (512<<4) | 10
    s32i    a8, a5, 0xa0
    movi    a8, 0
    s32i    a8, a5, 4
    s32i    a2, a5, 8
    movi    a8, (1<<31) | (1<<30) | (1<<20) | (1<<10)
    s32i    a8, a5, 0x0c            /* one cycle, zero fade step */
    movi    a8, (1<<4) | (1<<2)
    s32i    a8, a5, 0
    memw
    movi    a8, GPIO_OEN | 73        /* LEDC_LS_SIG_OUT0 */
    s32i    a8, a4, 0
    memw
    ret

    /* For the endpoints bypass PWM entirely. A normal GPIO high also
     * lets power_sleep shut down the display without a running timer. */
.Ldark:
    s32i    a6, a5, 0x08
    j       .Lstatic
.Lfull:
    s32i    a6, a5, 0x0c
.Lstatic:
    memw
    movi    a8, GPIO_OEN | 256
    s32i    a8, a4, 0
    memw
    l32i    a8, a3, 0x18
    movi    a9, ~LEDC_GATE
    and     a8, a8, a9
    s32i    a8, a3, 0x18
    memw
    ret
