/* Continuous RGB565 scanout on the ESP32-S3 LCD_CAM peripheral.
 *
 * The caller prepares pixels in DMA-accessible DRAM and wakes the ST7701.
 * This routine owns LCD_CAM and resets GDMA before using TX channel 0.
 * No ISR or CPU copies are required to keep refreshing the panel.
 *
 * Register layout: ESP-IDF v5.5.1 components/soc/esp32s3/register/soc/
 * Timing conventions: components/hal/esp32s3/include/hal/lcd_ll.h
 */

    .equ WIDTH,         320
    .equ ROWS,          205
    .equ REPEATS,       4
    .equ HEIGHT,        ROWS * REPEATS
    .equ STRIDE,        WIDTH * 2
    .equ DESC_SIZE,     12
    .equ DESC_FLAGS,    (1 << 31) | (STRIDE << 12) | STRIDE
    .equ DESC_EOF,      (1 << 30)

    .equ SYSTEM,        0x600c0000
    .equ CLK_EN1,       0x1c
    .equ RST_EN1,       0x24
    .equ LCD_DMA_MASK,  (1 << 8) | (1 << 6)
    .equ IO_MUX0,       0x60009004
    .equ GPIO,          0x60004000
    .equ GPIO_MATRIX0,  GPIO + 0x554
    .equ GPIO_OEN_SEL,  (1 << 10)

    .equ GDMA,          0x6003f000
    .equ OUT_CONF0,     0x60
    .equ OUT_CONF1,     0x64
    .equ OUT_INT_CLR,   0x74
    .equ OUT_LINK,      0x80
    .equ OUT_DSCR,      0x90
    .equ OUT_PERI_SEL,  0xa8
    .equ DMA_MISC_CONF, 0x3c8
    .equ BURST,         (1 << 5) | (1 << 4)
    .equ LINK_START,    (1 << 21)

    .equ LCD_CAM,       0x60041000
    .equ LCD_CLOCK,     0x00
    .equ LCD_USER,      0x14
    .equ LCD_MISC,      0x18
    .equ LCD_CTRL,      0x1c
    .equ LCD_CTRL1,     0x20
    .equ LCD_CTRL2,     0x24
    .equ LCD_INT_CLR,   0x70
    .equ LCD_UPDATE,    (1 << 20)
    .equ LCD_START,     (1 << 27)
    .equ LCD_RESET,     (1 << 28)
    .equ AFIFO_RESET,   (1 << 27)
    /* DOUT, two bytes per clock, continuous data phase. */
    .equ RGB_USER,      (1 << 24) | (1 << 23) | (1 << 13)
    /* Blanking on, auto next frame, FIFO threshold at reset value 17. */
    .equ RGB_MISC,      (1 << 26) | (1 << 25) | (17 << 1)

    /* Native panel profile: 386 clocks per line, 900 lines per frame. */
    .equ HSW,           6
    .equ HBP,           30
    .equ HFP,           30
    .equ VSW,           40
    .equ VBP,           20
    .equ VFP,           20
    .equ HTOTAL,        HSW + HBP + WIDTH + HFP
    .equ VTOTAL,        VSW + VBP + HEIGHT + VFP
    .equ CTRL,          (1 << 31) | ((VTOTAL - 1) << 21) | ((HEIGHT - 1) << 11) | (HSW + HBP - 1)
    .equ CTRL1,         ((HTOTAL - 1) << 20) | ((WIDTH - 1) << 8) | (VSW + VBP - 1)
    /* HSYNC and VSYNC idle high, DE idle low, HSYNC during blanking. */
    .equ CTRL2,         (1 << 23) | ((HSW - 1) << 16) | (1 << 9) | (1 << 7) | (VSW - 1)

    .section .bss
    .balign 16
    .ifdef CHECK
    .global lcd_descriptors
    .endif
    .type lcd_descriptors, @object
lcd_descriptors:
    .space DESC_SIZE * HEIGHT
    .size lcd_descriptors, . - lcd_descriptors

    .section .rodata
    /* GPIO number and matrix output signal. Generate the two write-one
     * output-enable masks here too, so only these pins are touched. */
    .set pins_lo, 0
    .set pins_hi, 0
    .macro route pin, signal
        .byte \pin, \signal
        .if \pin < 32
            .set pins_lo, pins_lo | (1 << \pin)
        .else
            .set pins_hi, pins_hi | (1 << (\pin - 32))
        .endif
    .endm
.Lroutes:
    route 21, 133                /* B0..4 = DATA0..4 */
    route  5, 134
    route 45, 135
    route 48, 136
    route 47, 137
    route 14, 138                /* G0..5 = DATA5..10 */
    route 13, 139
    route 12, 140
    route 11, 141
    route 10, 142
    route  9, 143
    route 17, 144                /* R0..4 = DATA11..15 */
    route 46, 145
    route  3, 146
    route  8, 147
    route 18, 148
    route 40, 150                /* DE */
    route 38, 151                /* HSYNC */
    route 39, 152                /* VSYNC */
    route 41, 154                /* PCLK */
.Lroutes_end:

    .section .text
    .balign 4
    .global lcd_start
    .type lcd_start, @function
lcd_start:
    /* call0 leaf. Preserve stack and a12..a15. Enable and reset the
     * two peripheral blocks without disturbing unrelated clock gates. */
    movi    a2, SYSTEM
    movi    a3, LCD_DMA_MASK
    l32i    a4, a2, CLK_EN1
    or      a4, a4, a3
    s32i    a4, a2, CLK_EN1
    memw
    l32i    a4, a2, RST_EN1
    or      a4, a4, a3
    s32i    a4, a2, RST_EN1
    memw
    xor     a4, a4, a3
    s32i    a4, a2, RST_EN1
    memw

    /* A descriptor is three words: flags/length/size, buffer, link.
     * Four descriptors read one row before advancing the source. */
    movi    a2, lcd_descriptors
    mov     a3, a2
    movi    a4, pixels
    movi    a5, DESC_FLAGS
    movi    a6, STRIDE
    movi    a7, ROWS
.Lrow:
    .rept REPEATS
        s32i    a5, a3, 0
        s32i    a4, a3, 4
        addi    a8, a3, DESC_SIZE
        s32i    a8, a3, 8
        mov     a3, a8
    .endr
    add     a4, a4, a6
    addi    a7, a7, -1
    bnez    a7, .Lrow
    /* Close the ring. Only the last physical row signals frame EOF. */
    addi    a3, a3, -DESC_SIZE
    movi    a5, DESC_FLAGS | DESC_EOF
    s32i    a5, a3, 0
    s32i    a2, a3, 8
    memw

    /* Function 1 uses the GPIO matrix, drive strength 2. Select GPIO
     * output enable explicitly and leave every non-display pin alone. */
    movi    a2, .Lroutes
    movi    a3, .Lroutes_end
    movi    a4, IO_MUX0
    movi    a5, GPIO_MATRIX0
    movi    a6, (1 << 12) | (2 << 10)
    movi    a7, GPIO_OEN_SEL
.Lpin:
    l8ui    a8, a2, 0
    l8ui    a9, a2, 1
    or      a9, a9, a7
    addx4   a10, a8, a5
    s32i    a9, a10, 0
    addx4   a10, a8, a4
    s32i    a6, a10, 0
    addi    a2, a2, 2
    bltu    a2, a3, .Lpin
    movi    a2, GPIO
    movi    a3, pins_lo
    movi    a4, pins_hi
    s32i    a3, a2, 0x24         /* GPIO_ENABLE_W1TS */
    s32i    a4, a2, 0x30         /* GPIO_ENABLE1_W1TS */
    memw

    /* The ROM can leave PLL160M gated. Use XTAL / (2 + 1/2) = 16 MHz
     * directly, independent of CPU and PLL clock settings. */
    movi    a2, LCD_CAM
    movi    a3, (1 << 31) | (1 << 29) | (2 << 23) | (1 << 17) | (2 << 9) | (1 << 6) | 1
    s32i    a3, a2, LCD_CLOCK
    memw
    movi    a3, CTRL
    s32i    a3, a2, LCD_CTRL
    movi    a3, CTRL1
    s32i    a3, a2, LCD_CTRL1
    movi    a3, CTRL2
    s32i    a3, a2, LCD_CTRL2
    movi    a3, RGB_MISC
    s32i    a3, a2, LCD_MISC
    movi    a3, RGB_USER | LCD_UPDATE
    s32i    a3, a2, LCD_USER
    memw
    movi    a3, RGB_USER | LCD_RESET
    s32i    a3, a2, LCD_USER
    memw
    movi    a3, RGB_MISC | AFIFO_RESET
    s32i    a3, a2, LCD_MISC
    movi    a3, 3
    s32i    a3, a2, LCD_INT_CLR
    memw

    /* TX0 peripheral 5 is LCD. Burst reads for data and descriptors.
     * Disable writeback so ownership never changes between frames. */
    movi    a4, GDMA
    movi    a5, 1 << 4
    s32i    a5, a4, DMA_MISC_CONF
    movi    a5, 5
    s32i    a5, a4, OUT_PERI_SEL
    movi    a5, 0
    s32i    a5, a4, OUT_CONF1
    movi    a5, BURST | 1
    s32i    a5, a4, OUT_CONF0
    memw
    movi    a5, BURST
    s32i    a5, a4, OUT_CONF0
    movi    a5, 0xff
    s32i    a5, a4, OUT_INT_CLR
    /* Only OUT_LINK takes a 20-bit address. In-memory links are full
     * DRAM addresses. Submit the address before pulsing START. */
    movi    a5, lcd_descriptors
    slli    a5, a5, 12
    srli    a5, a5, 12
    s32i    a5, a4, OUT_LINK
    memw
    movi    a6, LINK_START
    or      a5, a5, a6
    s32i    a5, a4, OUT_LINK
    memw

    /* Keep the LCD stopped for at least 1 us while DMA fills its FIFO,
     * even if CPU frequency is subsequently increased to 240 MHz. */
    movi    a5, 256
.Lprefill:
    addi    a5, a5, -1
    bnez    a5, .Lprefill
    movi    a3, RGB_USER | LCD_UPDATE
    s32i    a3, a2, LCD_USER
    memw
    movi    a3, RGB_USER | LCD_START
    s32i    a3, a2, LCD_USER
    memw
    ret
    .size lcd_start, . - lcd_start

/* a2=1 selects two pairs of rows per logical line. Every DMA descriptor
 * and every scanout row lives in internal SRAM, including in Free Play. */
.include "layout.inc"
.global lcd_planes
.balign 4
lcd_planes:
    movi    a3, pixels
    movi    a4, pixels2
    movnez  a3, a4, a2
    movi    a4, lcd_descriptors
    movi    a5, ROWS
    movi    a6, STRIDE
1:  s32i    a3, a4, 28
    s32i    a3, a4, 40
    add     a3, a3, a6
    addi    a4, a4, DESC_SIZE * REPEATS
    addi    a5, a5, -1
    bnez    a5, 1b
    memw
    movi    a2, 0
    ret

/* Copy a completed 160 x 205 indexed page to the live plane in raster order.
 * Start with 5..10 physical lines left in the old frame. DMA has already
 * consumed the top rows and hasn't prefetched the next frame yet. The
 * 80 lines of vertical blanking provide another 1.93 ms of headroom.
 * Keep polling bounded even if DMA stops. No interrupt flags are cleared.
 * Call from CPU0 only. ticks preserves a4..a11. */
.ifdef CHECK
.section .bss
.balign 4
.global page_timeouts, page_ticks
page_timeouts: .space 4
page_ticks:    .space 4
.section .text
.endif
.global lcd_page
.balign 4
lcd_page:
    mov     a11, a0
    rsr.ccount a10
    call0   ticks
    mov     a4, a2
    movi    a5, GDMA
    movi    a6, lcd_descriptors + (HEIGHT - 10) * DESC_SIZE
    movi    a7, 6 * DESC_SIZE
    movi    a8, 24 * TICKS_MS
.Lscan:
    l32i    a9, a5, OUT_DSCR
    sub     a9, a9, a6
    bltu    a9, a7, .Lpublish
    call0   ticks
    sub     a2, a2, a4
    bltu    a2, a8, .Lscan
.ifdef CHECK
    movi    a4, page_timeouts
    l32i    a5, a4, 0
    addi    a5, a5, 1
    s32i    a5, a4, 0
.endif
.Lpublish:
    rsr.ccount a2
    sub     a10, a2, a10
.ifdef CHECK
    call0   ticks
    mov     a9, a2
.endif
    movi    a4, page_pixels
    movi    a5, pixels
    movi    a6, page_pixels + CELLS * 2
    /* The producer has finished both the page and its palette selection. */
    movi    a7, state
    l32i    a3, a7, PAGE_PALETTE
    movi    a8, 0
    s32i    a8, a7, PAGE_PALETTE
.Lexpand:
    .irp k,0,1,2,3,4,5,6,7
        l8ui    a7, a4, \k
        addx4   a7, a7, a3
        l32i    a8, a7, 0
        s32i    a8, a5, \k * 4
    .endr
    addi    a4, a4, 8
    addi    a5, a5, 32
    bltu    a4, a6, .Lexpand
    memw
.ifdef CHECK
    call0   ticks
    sub     a2, a2, a9
    movi    a4, page_ticks
    l32i    a5, a4, 0
    maxu    a2, a2, a5
    s32i    a2, a4, 0
.endif
    mov     a2, a10
    mov     a0, a11
    ret
