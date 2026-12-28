/* Waveshare ESP32-S3-LCD-3.16, ST7701 control path.
 * GPIO0 is also BOOT. We can sink it for CS but must never source it.
 * The fixed 320x820 register values follow the manufacturer's panel
 * profile, with RGBCTRL set for active-low sync and active-high DE. */
.equ GPIO,  0x60004000
.equ SET,   0x08
.equ CLEAR, 0x0c
.equ CS,    1 << 0
.equ DATA,  1 << 1
.equ CLOCK, 1 << 2
.equ LIGHT, 1 << 6
.equ RESET, 1 << 16

.section .rodata
/* Number of arguments, wait in ms, command, arguments. */
.Lprofile:
    .byte  5,   0, 0xFF, 0x77, 0x01, 0x00, 0x00, 0x13
    .byte  1,   0, 0xEF, 0x08
    .byte  5,   0, 0xFF, 0x77, 0x01, 0x00, 0x00, 0x10
    .byte  2,   0, 0xC0, 0xE5, 0x02
    .byte  2,   0, 0xC1, 0x15, 0x0A
    .byte  2,   0, 0xC2, 0x07, 0x02
    .byte  3,   0, 0xC3, 0x00, 0x10, 0x08
    .byte  1,   0, 0xCC, 0x10
    .byte 16,   0, 0xB0, 0x00, 0x08, 0x51, 0x0D, 0xCE, 0x06, 0x00, 0x08, 0x08, 0x24, 0x05, 0xD0, 0x0F, 0x6F, 0x36, 0x1F
    .byte 16,   0, 0xB1, 0x00, 0x10, 0x4F, 0x0C, 0x11, 0x05, 0x00, 0x07, 0x07, 0x18, 0x02, 0xD3, 0x11, 0x6E, 0x34, 0x1F
    .byte  5,   0, 0xFF, 0x77, 0x01, 0x00, 0x00, 0x11
    .byte  1,   0, 0xB0, 0x4D
    .byte  1,   0, 0xB1, 0x37
    .byte  1,   0, 0xB2, 0x87
    .byte  1,   0, 0xB3, 0x80
    .byte  1,   0, 0xB5, 0x4A
    .byte  1,   0, 0xB7, 0x85
    .byte  1,   0, 0xB8, 0x21
    .byte  2,   0, 0xB9, 0x00, 0x13
    .byte  1,   0, 0xC0, 0x09
    .byte  1,   0, 0xC1, 0x78
    .byte  1,   0, 0xC2, 0x78
    .byte  1,   0, 0xD0, 0x88
    .byte  3, 100, 0xE0, 0x80, 0x00, 0x02
    .byte 11,   0, 0xE1, 0x0F, 0xA0, 0x00, 0x00, 0x10, 0xA0, 0x00, 0x00, 0x00, 0x60, 0x60
    .byte 13,   0, 0xE2, 0x30, 0x30, 0x60, 0x60, 0x45, 0xA0, 0x00, 0x00, 0x46, 0xA0, 0x00, 0x00, 0x00
    .byte  4,   0, 0xE3, 0x00, 0x00, 0x33, 0x33
    .byte  2,   0, 0xE4, 0x44, 0x44
    .byte 16,   0, 0xE5, 0x0F, 0x4A, 0xA0, 0xA0, 0x11, 0x4A, 0xA0, 0xA0, 0x13, 0x4A, 0xA0, 0xA0, 0x15, 0x4A, 0xA0, 0xA0
    .byte  4,   0, 0xE6, 0x00, 0x00, 0x33, 0x33
    .byte  2,   0, 0xE7, 0x44, 0x44
    .byte 16,   0, 0xE8, 0x10, 0x4A, 0xA0, 0xA0, 0x12, 0x4A, 0xA0, 0xA0, 0x14, 0x4A, 0xA0, 0xA0, 0x16, 0x4A, 0xA0, 0xA0
    .byte  7,   0, 0xEB, 0x02, 0x00, 0x4E, 0x4E, 0xEE, 0x44, 0x00
    .byte 16,   0, 0xED, 0xFF, 0xFF, 0x04, 0x56, 0x72, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x27, 0x65, 0x40, 0xFF, 0xFF
    .byte  6,   0, 0xEF, 0x08, 0x08, 0x08, 0x40, 0x3F, 0x64
    .byte  5,   0, 0xFF, 0x77, 0x01, 0x00, 0x00, 0x13
    .byte  2,   0, 0xE8, 0x00, 0x0E
    .byte  5,   0, 0xFF, 0x77, 0x01, 0x00, 0x00, 0x00
    .byte  0, 120, 0x11
    .byte  5,   0, 0xFF, 0x77, 0x01, 0x00, 0x00, 0x13
    .byte  2,  10, 0xE8, 0x00, 0x0C
    .byte  2,   0, 0xE8, 0x00, 0x00
    .byte  5,   0, 0xFF, 0x77, 0x01, 0x00, 0x00, 0x00
    .byte  1,   0, 0x3A, 0x55
    .byte  1,   0, 0x36, 0x00
    .byte  1,   0, 0x35, 0x00
    .byte  0,  20, 0x29
    .byte 0xff

.section .text
.global panel_init
.balign 4
panel_init:
    addi    a1, a1, -16
    s32i    a0, a1, 0
    s32i    a12, a1, 4
    movi    a7, GPIO
    movi    a8, CS | DATA | CLOCK | LIGHT | RESET
    s32i    a8, a7, 0x28           /* Disable outputs before routing. */
    movi    a2, 4
    s32i    a2, a7, 0x74           /* GPIO_PIN0.PAD_DRIVER = open drain */
    movi    a3, 0x60009004
    movi    a4, 0x60004554
    movi    a5, 0x500              /* GPIO output and output enable */
    movi    a2, 0x1b00             /* Input and pull-up on BOOT */
    s32i    a2, a3, 0
    s32i    a5, a4, 0
    movi    a2, 0x1800
    .irp pin, 1, 2, 6, 16
        s32i    a2, a3, 4 * \pin
        s32i    a5, a4, 4 * \pin
    .endr
    movi    a2, DATA | CLOCK | RESET
    s32i    a2, a7, CLEAR
    movi    a2, CS | LIGHT         /* Release CS, dim active-low backlight. */
    s32i    a2, a7, SET
    memw
    s32i    a8, a7, 0x24
    memw
    movi    a2, 20
    call0   delay_ms
    movi    a7, GPIO
    movi    a2, RESET
    s32i    a2, a7, SET
    memw
    movi    a2, 120
    call0   delay_ms

    movi    a12, .Lprofile
.Lcommand:
    l8ui    a3, a12, 0
    movi    a4, 255
    beq     a3, a4, .Ldone
    l8ui    a2, a12, 1             /* Post-command wait */
    addi    a12, a12, 2
    movi    a7, GPIO
    movi    a4, CS
    s32i    a4, a7, CLEAR
    memw
    movi    a4, 0                  /* D/C = 0 for the command */
    movi    a8, DATA
    movi    a9, CLOCK
.Lbyte:
    l8ui    a5, a12, 0
    or      a5, a5, a4
    addi    a12, a12, 1
    movi    a6, 9
.Lbit:
    bbci    a5, 8, 1f
    s32i    a8, a7, SET
    j       2f
1:  s32i    a8, a7, CLEAR
2:  memw
    movi    a10, 16
3:  addi    a10, a10, -1
    bnez    a10, 3b
    s32i    a9, a7, SET            /* Rising edge samples the data. */
    memw
    movi    a10, 16
4:  addi    a10, a10, -1
    bnez    a10, 4b
    s32i    a9, a7, CLEAR
    memw
    slli    a5, a5, 1
    addi    a6, a6, -1
    bnez    a6, .Lbit
    movi    a4, 0x100              /* D/C = 1 for parameters */
    addi    a3, a3, -1
    bgez    a3, .Lbyte
    movi    a4, CS
    s32i    a4, a7, SET
    memw
    addi    a2, a2, 5              /* Allow for the BOOT pull-up and capacitor. */
    call0   delay_ms
    j       .Lcommand

.Ldone:
    movi    a7, GPIO
    movi    a4, CS
    s32i    a4, a7, 0x28           /* Return GPIO0 to input only. */
    memw
    l32i    a0, a1, 0
    l32i    a12, a1, 4
    addi    a1, a1, 16
    ret

.global backlight_on
.balign 4
backlight_on:
    movi    a2, GPIO
    movi    a3, LIGHT
    s32i    a3, a2, CLEAR
    memw
    ret
