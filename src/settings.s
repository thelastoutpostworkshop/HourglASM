/* HourglASM v1 settings journal. This code and its stack live entirely in
 * internal RAM. Call on CPU0 with the worker and PSRAM users quiescent.
 * Returns 1 for loaded/saved/unchanged, 0 for missing/disabled/error.
 *
 * Build with PERSIST only for a 16 MiB standalone flash image. USB RAM
 * runs and test builds contain no SPI operations from this module. */
.include "layout.inc"
.section .text
.global settings_load, settings_save
.ifndef PERSIST
.balign 4
settings_load:
settings_save:
    movi    a2, 0
    ret
.else

/* Last two 4 KiB sectors. A 32-byte slot cannot cross a 256-byte page.
 * Hour | glA1 | generation | 8 preferences | CRC32 | ~CRC32 | commit.
 * The final word gets its own program command after readback. */
.equ BANK0,      0xffe000
.equ BANK1,      0xfff000
.equ LIMIT,      0x1000000
.equ STAMP0,     0x72756f48
.equ STAMP1,     0x31416c67
.equ COMMIT,     0x21564153            /* "SAV!" */

/* SPI1, ESP32-S3 spi_mem_reg.h and spimem_flash_ll.h. SPI0 is left alone.
 * Commands below are standard single-lane JEDEC operations. No chip erase,
 * no status-register writes, no changes to flash protection. */
.equ SPI1,       0x60002000
.equ W0,         0x58
.equ ADDRESS,    1<<30
.equ INPUT,      1<<28
.equ OUTPUT,     1<<27

/* Transaction frame. a12 is the load/save flag, a13 points at ROW,
 * a14 holds a physical byte address, a15 is the SPI1 peripheral base. */
.equ GENERATION, 20
.equ LATEST,     24
.equ AVAILABLE,  28
.equ FOREIGN,    32
.equ PREF0,      36
.equ PREF1,      40
.equ REGS,       44
.equ STATUS_RA,  124
.equ ROW,        128
.equ FRAME_SIZE, 160

.section .rodata
/* State word index, minimum, maximum. Disk order is stable even if the
 * offsets in layout.inc change. Validate every field before applying any. */
.Lfields:
    .byte PALETTE/4,  0, THEME_COUNT-1
    .byte PRESET/4,   0, PRESET_COUNT-1
    .byte MODE/4,     0, 1
    .byte MATERIAL/4, 0, 6
    .byte BRIGHT/4,   1, 10
    .byte SAVER_ID/4, 0, 6
    .byte TIMEOUT/4,  0, 5
    .byte AUTO_DIM/4, 0, 1
.Lfields_end:

.section .text
.balign 4
settings_load:
    movi    a2, 0
    j       .Ljournal
.balign 4
settings_save:
    movi    a2, 1
.Ljournal:
    addi    a1, a1, -FRAME_SIZE / 2
    addi    a1, a1, -FRAME_SIZE / 2
    s32i    a0,  a1, 0
    s32i    a12, a1, 4
    s32i    a13, a1, 8
    s32i    a14, a1, 12
    s32i    a15, a1, 16
    mov     a12, a2
    movi    a13, ROW
    add     a13, a1, a13
    movi    a15, SPI1
    l32i    a3, a15, 0
    movi    a2, 0
    bnez    a3, .Lreturn             /* another user owns the bus */
    s32i    a2, a1, GENERATION
    s32i    a2, a1, LATEST
    s32i    a2, a1, AVAILABLE
    s32i    a2, a1, FOREIGN

    /* Preserve the SPI1 configuration and all eight scratch data words. */
    .set pos, REGS
    .irp reg, 4,8,0x14,0x18,0x1c,0x20,0x24,0x28,0x34,0x3c,0xe0,0x58,0x5c,0x60,0x64,0x68,0x6c,0x70,0x74
        l32i    a3, a15, \reg
        s32i    a3, a1, pos
        .set pos, pos+4
    .endr
    movi    a3, 2                    /* CS0 only, never PSRAM CS1 */
    s32i    a3, a15, 0x34
    movi    a3, 1<<21                /* WP high, single-lane slow read */
    s32i    a3, a15, 8
    movi    a3, 0x070307             /* MSPI clock / 8 */
    s32i    a3, a15, 0x14
    movi    a3, 23<<26               /* 24-bit addressing */
    s32i    a3, a15, 0x1c
    l32i    a3, a15, 0x3c
    movi    a4, ~2
    and     a3, a3, a4
    s32i    a3, a15, 0x3c
    movi    a3, 0
    s32i    a3, a15, 0xe0            /* SDR */
    memw

    /* Verify capacity before using a high address. Confirm the installed
     * S3 DIO header and entry at two distinct byte offsets. A bus that
     * only returns FF must never be mistaken for an empty journal. */
    movi    a2, 0x9f
    movi    a3, INPUT
    movi    a4, 23
    call0   .Ltransaction
    beqz    a2, .Lfail
    l32i    a3, a15, W0
    extui   a4, a3, 16, 8
    movi    a5, 0x18
    bne     a4, a5, .Lfail
    extui   a4, a3, 0, 8
    beqz    a4, .Lfail
    movi    a5, 255
    beq     a4, a5, .Lfail
    movi    a14, 0
    call0   .Lread
    beqz    a2, .Lfail
    l32i    a3, a15, W0
    movi    a4, 0x400202e9
    bne     a3, a4, .Lfail
    l32i    a3, a15, W0+4
    movi    a4, _start
    bne     a3, a4, .Lfail
    movi    a14, 4
    call0   .Lread
    beqz    a2, .Lfail
    l32i    a3, a15, W0
    movi    a4, _start
    bne     a3, a4, .Lfail
    l32i    a3, a15, W0+8
    extui   a3, a3, 0, 16
    movi    a4, 9
    bne     a3, a4, .Lfail

    /* Scan both sectors, including holes. A foreign nonblank slot blocks
     * all writes, even when another sector has valid HourglASM records.
     * Torn records with both stamps are ours but cannot win the scan. */
    movi    a14, BANK0
.Lscan:
    call0   .Lread
    beqz    a2, .Lfail
    call0   .Lblank
    beqz    a2, .Loccupied
    l32i    a3, a1, AVAILABLE
    bnez    a3, .Lnext
    s32i    a14, a1, AVAILABLE
    j       .Lnext
.Loccupied:
    .irp off, 0,4,8,12,16,20,24,28
        l32i    a3, a15, W0+\off
        s32i    a3, a13, \off
    .endr
    l32i    a3, a13, 0
    movi    a4, STAMP0
    bne     a3, a4, .Lforeign
    l32i    a3, a13, 4
    movi    a4, STAMP1
    bne     a3, a4, .Lforeign
    l32i    a3, a13, 28
    movi    a4, COMMIT
    bne     a3, a4, .Lnext
    call0   .Lcrc
    l32i    a3, a13, 20
    bne     a2, a3, .Lnext
    l32i    a3, a13, 24
    movi    a4, -1
    xor     a3, a3, a4
    bne     a2, a3, .Lnext
    call0   .Lranges
    beqz    a2, .Lnext
    l32i    a3, a13, 8
    l32i    a4, a1, GENERATION
    bgeu    a4, a3, .Lnext
    s32i    a3, a1, GENERATION
    s32i    a14, a1, LATEST
    l32i    a3, a13, 12
    l32i    a4, a13, 16
    s32i    a3, a1, PREF0
    s32i    a4, a1, PREF1
    j       .Lnext
.Lforeign:
    movi    a3, 1
    s32i    a3, a1, FOREIGN
.Lnext:
    addi    a14, a14, 32
    movi    a3, LIMIT
    bltu    a14, a3, .Lscan
    bnez    a12, .Lsave

    l32i    a3, a1, GENERATION
    beqz    a3, .Lfail
    movi    a3, state
    movi    a4, .Lfields
    movi    a5, .Lfields_end
    addi    a6, a1, PREF0
1:  l8ui    a7, a4, 0
    addx4   a7, a7, a3
    l8ui    a8, a6, 0
    s32i    a8, a7, 0
    addi    a4, a4, 3
    addi    a6, a6, 1
    bltu    a4, a5, 1b
    j       .Lok

.Lsave:
    l32i    a3, a1, FOREIGN
    bnez    a3, .Lfail
    movi    a3, state
    movi    a4, .Lfields
    movi    a5, .Lfields_end
    addi    a6, a13, 12
1:  l8ui    a7, a4, 0
    addx4   a7, a7, a3
    l32i    a8, a7, 0
    srli    a9, a8, 8
    bnez    a9, .Lfail
    s8i     a8, a6, 0
    addi    a4, a4, 3
    addi    a6, a6, 1
    bltu    a4, a5, 1b
    call0   .Lranges
    beqz    a2, .Lfail
    l32i    a3, a1, GENERATION
    beqz    a3, .Lbuild
    l32i    a4, a13, 12
    l32i    a5, a1, PREF0
    bne     a4, a5, .Lbuild
    l32i    a4, a13, 16
    l32i    a5, a1, PREF1
    beq     a4, a5, .Lok             /* already durable */

.Lbuild:
    addi    a3, a3, 1
    beqz    a3, .Lfail               /* never wrap generation */
    s32i    a3, a13, 8
    movi    a4, STAMP0
    movi    a5, STAMP1
    s32i    a4, a13, 0
    s32i    a5, a13, 4
    call0   .Lcrc
    movi    a3, -1
    xor     a4, a2, a3
    s32i    a2, a13, 20
    s32i    a4, a13, 24
    s32i    a3, a13, 28

    l32i    a14, a1, AVAILABLE
    bnez    a14, .Lappend
    /* Reclaim only a fully recognised sector, never the one holding
     * the latest valid record. No valid copy means no erase. */
    l32i    a3, a1, LATEST
    beqz    a3, .Lfail
    movi    a14, BANK0
    movi    a4, BANK1
    bgeu    a3, a4, 2f
    mov     a14, a4
2:
    movi    a6, 0x20
    movi    a7, 0
    mov     a8, a13
    call0   .Lwrite
    beqz    a2, .Lfail
    movi    a11, 128
1:  call0   .Lread
    beqz    a2, .Lfail
    call0   .Lblank
    beqz    a2, .Lfail
    addi    a14, a14, 32
    addi    a11, a11, -1
    bnez    a11, 1b
    movi    a3, 4096
    sub     a14, a14, a3
.Lappend:
    call0   .Lread
    beqz    a2, .Lfail
    call0   .Lblank
    beqz    a2, .Lfail
    movi    a6, 2
    movi    a7, 28
    mov     a8, a13
    call0   .Lwrite
    beqz    a2, .Lfail
    call0   .Lverify
    beqz    a2, .Lfail
    movi    a3, COMMIT
    s32i    a3, a13, 28
    addi    a14, a14, 28
    movi    a6, 2
    movi    a7, 4
    addi    a8, a13, 28
    call0   .Lwrite
    beqz    a2, .Lfail
    addi    a14, a14, -28
    call0   .Lverify
    beqz    a2, .Lfail
.Lok:
    movi    a2, 1
    j       .Lrestore
.Lfail:
    movi    a2, 0
.Lrestore:
    .set pos, REGS
    .irp reg, 4,8,0x14,0x18,0x1c,0x20,0x24,0x28,0x34,0x3c,0xe0,0x58,0x5c,0x60,0x64,0x68,0x6c,0x70,0x74
        l32i    a3, a1, pos
        s32i    a3, a15, \reg
        .set pos, pos+4
    .endr
    memw
.Lreturn:
    l32i    a0,  a1, 0
    l32i    a12, a1, 4
    l32i    a13, a1, 8
    l32i    a14, a1, 12
    l32i    a15, a1, 16
    addi    a1, a1, FRAME_SIZE / 2
    addi    a1, a1, FRAME_SIZE / 2
    ret

.balign 4
.Lranges:
    movi    a2, 0
    movi    a3, .Lfields
    movi    a4, .Lfields_end
    addi    a5, a13, 12
1:  l8ui    a6, a5, 0
    l8ui    a7, a3, 1
    l8ui    a8, a3, 2
    bltu    a6, a7, 2f
    bltu    a8, a6, 2f
    addi    a3, a3, 3
    addi    a5, a5, 1
    bltu    a3, a4, 1b
    movi    a2, 1
2:  ret

/* Reflected CRC-32/ISO-HDLC over the stamp, generation and preferences. */
.balign 4
.Lcrc:
    movi    a2, -1
    movi    a3, 0xedb88320
    mov     a4, a13
    addi    a5, a13, 20
1:  l8ui    a6, a4, 0
    xor     a2, a2, a6
    movi    a6, 8
2:  extui   a7, a2, 0, 1
    neg     a7, a7
    and     a7, a7, a3
    srli    a2, a2, 1
    xor     a2, a2, a7
    addi    a6, a6, -1
    bnez    a6, 2b
    addi    a4, a4, 1
    bltu    a4, a5, 1b
    movi    a3, -1
    xor     a2, a2, a3
    ret

.balign 4
.Lverify:
    mov     a9, a0
    call0   .Lread
    mov     a0, a9
    beqz    a2, 2f
    addi    a3, a15, W0
    mov     a4, a13
    addi    a5, a13, 32
    movi    a2, 0
1:  l32i    a6, a3, 0
    l32i    a7, a4, 0
    bne     a6, a7, 2f
    addi    a3, a3, 4
    addi    a4, a4, 4
    bltu    a4, a5, 1b
    movi    a2, 1
2:  ret

.balign 4
.Lblank:
    movi    a2, 0
    addi    a3, a15, W0
    addi    a4, a3, 32
1:  l32i    a5, a3, 0
    bnei    a5, -1, 2f
    addi    a3, a3, 4
    bltu    a3, a4, 1b
    movi    a2, 1
2:  ret

/* Only three mutating operations exist: erase one whole bank, write a
 * slot body, write its commit marker. Check operation, length, alignment
 * and the full address before ever sending WREN. a6=opcode, a7=byte count,
 * a8=source, a14=address. a9 is reserved for the return address. */
.balign 4
.Lwrite:
    mov     a9, a0
    movi    a2, BANK0
    bltu    a14, a2, .Lbad_write
    movi    a2, LIMIT
    bgeu    a14, a2, .Lbad_write
    beqi    a6, 2, .Lpage
    bnei    a6, 32, .Lbad_write
    bnez    a7, .Lbad_write
    extui   a2, a14, 0, 12
    bnez    a2, .Lbad_write
    j       .Lwren
.Lpage:
    extui   a2, a14, 0, 5
    movi    a3, 28
    beqi    a7, 4, 1f
    bne     a7, a3, .Lbad_write
    bnez    a2, .Lbad_write
    j       .Lwren
1:  bne     a2, a3, .Lbad_write
.Lwren:
    call0   .Lstatus
    beqz    a2, .Lbad_write
    bnez    a3, .Lbad_write
    movi    a2, 6                    /* Write enable */
    movi    a3, 0
    movi    a4, 0
    call0   .Ltransaction
    beqz    a2, .Lbad_write
    call0   .Lstatus
    beqz    a2, .Lbad_write
    bnei    a3, 2, .Ldisarm
    s32i    a14, a15, 4
    movi    a3, ADDRESS
    movi    a4, 0
    beqz    a7, .Lissue
    addi    a2, a15, W0
    add     a4, a8, a7
1:  l32i    a5, a8, 0
    s32i    a5, a2, 0
    addi    a2, a2, 4
    addi    a8, a8, 4
    bltu    a8, a4, 1b
    movi    a3, ADDRESS | OUTPUT
    slli    a4, a7, 3
    addi    a4, a4, -1
.Lissue:
    mov     a2, a6
    call0   .Ltransaction
    beqz    a2, .Lbad_write
    /* Allow at least one second for a sector erase up to 240 MHz. This timing
     * is independent of display frames and wraps with CCOUNT. */
    rsr.ccount a10
    movi    a11, 240000000
.Lpoll:
    call0   .Lstatus
    beqz    a2, .Lbad_write
    bbci    a3, 0, .Lcomplete
    rsr.ccount a4
    sub     a4, a4, a10
    bltu    a4, a11, .Lpoll
    j       .Lbad_write
.Lcomplete:
    bnez    a3, .Ldisarm
    mov     a0, a9
    ret
.Ldisarm:
    movi    a2, 4                    /* WRDI after a rejected command */
    movi    a3, 0
    movi    a4, 0
    call0   .Ltransaction
.Lbad_write:
    movi    a2, 0
    mov     a0, a9
    ret

.balign 4
.Lstatus:
    s32i    a0, a1, STATUS_RA
    movi    a2, 5
    movi    a3, INPUT
    movi    a4, 7
    call0   .Ltransaction
    l32i    a0, a1, STATUS_RA
    l32i    a3, a15, W0
    extui   a3, a3, 0, 2             /* WEL and WIP */
    ret

.balign 4
.Lread:
    s32i    a14, a15, 4
    movi    a2, 3
    movi    a3, ADDRESS | INPUT
    movi    a4, 255                  /* 32 bytes, no dummy cycles */
    j       .Ltransaction

/* a2 opcode, a3 phases, a4 data bits minus one. Only a2..a5 clobbered.
 * USER consumes a right-aligned address on ESP32-S3. Keep CS asserted
 * exactly for this command. All transaction waits have a finite bound. */
.balign 4
.Ltransaction:
    movi    a5, (1<<31) | (1<<7) | (1<<6)
    or      a3, a3, a5
    s32i    a3, a15, 0x18
    movi    a5, 7<<28
    or      a2, a2, a5
    s32i    a2, a15, 0x20
    s32i    a4, a15, 0x24
    s32i    a4, a15, 0x28
    memw
    l32i    a3, a15, 0x34             /* refuse ambiguous chip selection */
    extui   a3, a3, 0, 2
    bnei    a3, 2, 3f
    movi    a3, 1<<18
    s32i    a3, a15, 0
    memw
    movi    a4, 8192
1:  l32i    a3, a15, 0
    beqz    a3, 2f
    addi    a4, a4, -1
    bnez    a4, 1b
3:  movi    a2, 0
    ret
2:  movi    a2, 1
    ret
.endif
