/* Waveshare ESP32-S3-LCD-3.16: QMI8658 over the shared I2C bus.
 * GPIO7 = SCL, GPIO15 = SDA. Both are open drain with pull-ups.
 * Functions follow call0. Private helpers keep the bus in a6:a8.
 */
    .equ GPIO_BASE,       0x60004000
    .equ OUT_SET,         0x08
    .equ OUT_CLEAR,       0x0c
    .equ ENABLE_SET,      0x24
    .equ ENABLE_CLEAR,    0x28
    .equ GPIO_IN,         0x3c
    .equ SCL,             7
    .equ SDA,             15
    .equ WHO_AM_I,        0x00
    .equ CTRL1,           0x02
    .equ CTRL2,           0x03
    .equ CTRL7,           0x08
    .equ AX_L,            0x35

    .section .bss
.Limu_addr:
    .space 1                        /* 8-bit write address, zero if absent */

    .section .text
    .literal_position

/* Conservative phase delay for CPU clocks up to 240 MHz. A slower clock
 * lengthens the bus transaction without changing the sensor sample rate. */
    .macro phase
    movi    a11, 160
1:  addi    a11, a11, -1
    bnez    a11, 1b
    .endm

    .macro high_clock fail
    s32i    a7, a6, OUT_SET
    memw
    movi    a11, 1024               /* Bound clock stretching or a stuck bus. */
1:  l32i    a9, a6, GPIO_IN
    bbsi    a9, SCL, 2f
    addi    a11, a11, -1
    bnez    a11, 1b
    j       \fail
2:  phase
    .endm

.Lbus:
    movi    a6, GPIO_BASE
    movi    a7, 1 << SCL
    movi    a8, 1 << SDA
    ret

/* Return WHO_AM_I (5) in a2 on success or zero on failure. Allow about
 * 30 ms after enabling the accelerometer for the first settled sample. */
    .global imu_init
    .type imu_init, @function
    .align 4
imu_init:
    addi    a1, a1, -16
    s32i    a0, a1, 12
    call0   .Lbus
    or      a2, a7, a8
    s32i    a2, a6, ENABLE_CLEAR
    movi    a3, 4                   /* GPIO_PINn.PAD_DRIVER = open drain */
    s32i    a3, a6, 0x90
    s32i    a3, a6, 0xb0
    movi    a3, 0x60004554          /* GPIO_FUNC0_OUT_SEL_CFG */
    movi    a4, 0x500               /* GPIO output data and output enable */
    s32i    a4, a3, 4 * SCL
    s32i    a4, a3, 4 * SDA
    movi    a3, 0x60009004          /* IO_MUX_GPIO0 */
    movi    a4, 0x1b00              /* Function 1, drive 2, input, pull-up */
    s32i    a4, a3, 4 * SCL
    s32i    a4, a3, 4 * SDA
    s32i    a2, a6, OUT_SET
    memw
    s32i    a2, a6, ENABLE_SET
    memw
    phase

    /* A reset mid-read can leave the slave driving SDA. Finish the byte. */
    l32i    a9, a6, GPIO_IN
    bbsi    a9, SDA, .Lprobe
    movi    a10, 9
.Lrecover:
    s32i    a7, a6, OUT_CLEAR
    memw
    phase
    high_clock .Linit_fail
    addi    a10, a10, -1
    bnez    a10, .Lrecover

.Lprobe:
    movi    a5, 0x6a << 1
.Ltry:
    movi    a2, WHO_AM_I
    movi    a3, 1
    mov     a4, a1
    call0   .Ltransfer
    beqz    a2, .Lnext_addr
    l8ui    a2, a1, 0
    beqi    a2, 5, .Lconfigure
.Lnext_addr:
    addi    a5, a5, 2
    movi    a2, 0x6b << 1
    beq     a5, a2, .Ltry
.Linit_fail:
    movi    a5, 0
    movi    a2, 0
    j       .Linit_finish

    .macro configure reg, value
    movi    a2, \reg
    movi    a3, 0
    movi    a4, \value
    call0   .Ltransfer
    beqz    a2, .Linit_fail
    .endm
.Lconfigure:
    configure CTRL7, 0              /* Disable sensors before changing range. */
    configure CTRL1, 0x40           /* Burst address increment, little endian */
    configure CTRL2, 0x06           /* +/-2 g, 125 Hz */
    configure CTRL7, 1              /* Accelerometer only */
    movi    a2, 5
.Linit_finish:
    movi    a3, .Limu_addr
    s8i     a5, a3, 0
    l32i    a0, a1, 12
    addi    a1, a1, 16
    ret
    .size imu_init, . - imu_init

/* Return raw signed X, Y, Z in a2, a3, a4 (16384 counts/g).
 * No screen rotation or gravity sign is assumed. Failure returns 0,0,0. */
    .global imu_read
    .type imu_read, @function
    .align 4
imu_read:
    addi    a1, a1, -16
    s32i    a0, a1, 12
    movi    a5, .Limu_addr
    l8ui    a5, a5, 0
    beqz    a5, .Lread_fail
    call0   .Lbus
    movi    a2, AX_L
    movi    a3, 6
    mov     a4, a1
    call0   .Ltransfer
    beqz    a2, .Lread_fail
    l16si   a2, a1, 0
    l16si   a3, a1, 2
    l16si   a4, a1, 4
    j       .Lread_done
.Lread_fail:
    movi    a2, 0
    movi    a3, 0
    movi    a4, 0
.Lread_done:
    l32i    a0, a1, 12
    addi    a1, a1, 16
    ret
    .size imu_read, . - imu_read

/* a2 register, a3 read length (0 = write), a4 destination or write byte,
 * a5 write address. The transmit path releases SDA for the ninth clock. */
    .macro send_byte reg
    slli    a10, \reg, 1
    addi    a10, a10, 1
    call0   .Lexchange
    bbsi    a10, 0, .Lnack
    .endm

    .align 4
.Ltransfer:
    addi    a1, a1, -16
    s32i    a0, a1, 12
    high_clock .Labort
    l32i    a9, a6, GPIO_IN
    bbci    a9, SDA, .Labort
    s32i    a8, a6, OUT_CLEAR       /* START */
    memw
    phase
    s32i    a7, a6, OUT_CLEAR
    memw
    phase
    send_byte a5
    send_byte a2
    bnez    a3, .Lrestart
    send_byte a4
    j       .Lok
.Lrestart:
    /* The last ACK cycle left SDA released and SCL low. */
    high_clock .Labort
    s32i    a8, a6, OUT_CLEAR       /* Repeated START */
    memw
    phase
    s32i    a7, a6, OUT_CLEAR
    memw
    phase
    addi    a2, a5, 1
    send_byte a2
.Lreceive:
    movi    a10, 0x1fe             /* Receive eight bits and send ACK. */
    bnei    a3, 1, .Lmore
    addi    a10, a10, 1            /* NACK ends the burst. */
.Lmore:
    call0   .Lexchange
    bltz    a10, .Labort
    extui   a10, a10, 1, 8
    s8i     a10, a4, 0
    addi    a4, a4, 1
    addi    a3, a3, -1
    bnez    a3, .Lreceive
.Lok:
    movi    a2, 1
    j       .Lstop
.Lnack:
    movi    a2, 0
.Lstop:
    s32i    a8, a6, OUT_CLEAR
    memw
    phase
    high_clock .Labort
    j       .Lrelease
.Labort:
    movi    a2, 0
.Lrelease:
    or      a9, a7, a8
    s32i    a9, a6, OUT_SET         /* STOP or release both lines on error */
    memw
    phase
    l32i    a0, a1, 12
    addi    a1, a1, 16
    ret

/* Shift nine wire bits out and the sampled SDA levels back into a10.
 * Bit 8 goes first. A one releases SDA so another device can pull it low.
 * Return -1 on a clock timeout, which also looks like a missing ACK. */
    .align 4
.Lexchange:
    s32i    a2, a1, 8
    movi    a2, 9
.Lbit:
    bbsi    a10, 8, .Lone
    s32i    a8, a6, OUT_CLEAR
    j       .Lwait
.Lone:
    s32i    a8, a6, OUT_SET
.Lwait:
    memw
    phase
    high_clock .Ltimeout
    l32i    a9, a6, GPIO_IN
    extui   a9, a9, SDA, 1
    slli    a10, a10, 1
    or      a10, a10, a9
    s32i    a7, a6, OUT_CLEAR
    memw
    phase
    addi    a2, a2, -1
    bnez    a2, .Lbit
    j       .Lexchange_done
.Ltimeout:
    movi    a10, -1
.Lexchange_done:
    l32i    a2, a1, 8
    ret
