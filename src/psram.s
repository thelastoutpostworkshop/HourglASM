# ESP32-S3R8 octal PSRAM, bare metal call0 ABI.
# Run once with core 1 held, LCD stopped and no code or data in external memory.
# Direct register translations of ESP-IDF v5.5.1 esp_psram_impl_octal.c,
# esp32s3/hal/{mspi_ll,mmu_ll}.h and the S3 ROM D-cache setup sequence.
#
# CPU0 and CPU1 share one D-cache. Serialize cache maintenance and finish
# writing a range before handing it to DMA. No ROM or IDF runtime calls.

.equ SPI1,       0x60002000
.equ SPI0,       0x60003000
.equ EXTMEM,     0x600c4000
.equ PSRAM_BASE, 0x3c800000
.equ PSRAM_END,  0x3d000000
.equ PSRAM_MMU,  0x600c5200       # slot 128 of the shared 64 KiB-page MMU
.equ PROBE,      0x5a6b7c8d

.section .bss
.balign 4
.global psram_status, psram_error, psram_id, psram_probe
psram_status: .space 4            # 1 only after all checks pass
psram_error:  .space 4            # failing stage below, or 0
psram_id:     .space 4            # MR0..3, MR0 in low byte
psram_probe:  .space 4            # last physical or failing cached read

.section .rodata
.balign 4
.Lclocks:
    # core clocks 80, 120, 160, 240 MHz. SPI1 probing at 20 MHz.
    .word 0x30103, 0x50205, 0x70307, 0xb050b
    # SPI0 PSRAM up to 40 MHz, using only even divisors.
    .word 0x10001, 0x30103, 0x30103, 0x50205

.section .text
# Only SPI1 USER transactions are used, with CS0 (flash) masked. These
# registers are restored before proceeding to SPI0 cached memory access.
.macro spi1_context save
    .set slot, 20
    .irp reg, 0x04,0x08,0x14,0x18,0x1c,0x20,0x24,0x28,0x3c,0x58,0xe0,0x34
        .if \save
            l32i a2, a12, \reg
            s32i a2, a1, slot
        .else
            l32i a2, a1, slot
            s32i a2, a12, \reg
        .endif
        .set slot, slot+4
    .endr
    memw
.endm

# a6 holds write data. Read data returned in a6. All commands use 16-bit
# opcode, 32-bit address, optional dummy and exactly one data direction.
.macro opi cmd, addr, dummy, bits, write
    movi a2, 0xf0000000 | \cmd
    movi a3, \addr
    .if \dummy
        movi a4, 0x7c000000 | (\dummy - 1)
    .else
        movi a4, 0x7c000000
    .endif
    movi a5, \bits - 1
    .if \write
        .if \dummy
            movi a7, 0xe8000000
        .else
            movi a7, 0xc8000000
        .endif
    .else
        movi a6, 0
        movi a7, 0xf0000000
    .endif
    call0 .Ltransaction
    beqz a2, .Lspi_timeout
.endm

.balign 4
.Ltransaction:
    s32i a2, a12, 0x20             # USER2
    s32i a3, a12, 0x04             # ADDR
    s32i a4, a12, 0x1c             # USER1
    s32i a7, a12, 0x18             # USER
    movi a8, 0
    movi a9, 0
    # Bit 27 selects output, even when the payload itself is zero.
    extui a10, a7, 27, 1
    moveqz a9, a5, a10
    movnez a8, a5, a10
    s32i a8, a12, 0x24             # MOSI_DLEN
    s32i a9, a12, 0x28             # MISO_DLEN
    s32i a6, a12, 0x58             # clear W0 before a read
    memw
    movi a2, 0
    l32i a3, a12, 0x34
    extui a3, a3, 0, 2
    bnei a3, 1, .Ltransaction_end
    movi a3, 1 << 18               # USR, never a flash programming command
    s32i a3, a12, 0
    memw
    movi a4, 0x100000
.Lspi_busy:
    l32i a3, a12, 0
    beqz a3, .Lspi_done
    addi a4, a4, -1
    bnez a4, .Lspi_busy
    ret
.Lspi_done:
    l32i a6, a12, 0x58
    movi a2, 1
.Ltransaction_end:
    ret

.balign 4
.global psram_init
psram_init:
    addi a1, a1, -80
    s32i a0,  a1, 0
    s32i a12, a1, 4
    s32i a13, a1, 8
    s32i a14, a1, 12
    s32i a15, a1, 16
    movi a12, SPI1
    movi a13, SPI0
    movi a14, psram_status
    movi a15, 1                    # unexpected bus state / ECC
    l32i a2, a12, 0
    bnez a2, .Lreturn
    movi a2, 0x60026058            # SYSCON_SRAM_ACE0_ATTR
    l32i a2, a2, 0
    bbsi a2, 8, .Lreturn

    spi1_context 1
    movi a2, 1                     # CS0 disabled, CS1 enabled
    s32i a2, a12, 0x34
    memw

    # Native MSPI IO mux on the S3R8 package. Keep CS0 high and retain
    # the original flash interface. D4..7 and DQS select function 4.
    movi a2, 0x60009004
    movi a3, 0x0f00
    .irp pin, 26,27,28,29,30,31,32
        s32i a3, a2, 4*\pin
    .endr
    movi a3, 0x4f00
    .irp pin, 33,34,35,36,37
        s32i a3, a2, 4*\pin
    .endr
    movi a2, 0x60004154
    movi a3, 0
    .irp signal, 0,1,2,3,7,8,9,10,11
        s32i a3, a2, 4*\signal
    .endr
    l32i a2, a13, 0x3fc
    movi a3, 31
    or a2, a2, a3
    s32i a2, a13, 0x3fc
    l32i a2, a13, 0xdc             # CS1 setup, hold and minimum high time
    movi a3, 0x81fff000
    and a2, a2, a3
    movi a3, 0x0400018f
    or a2, a2, a3
    s32i a2, a13, 0xdc

    l32i a2, a13, 0xec
    extui a2, a2, 0, 2
    movi a3, .Lclocks
    addx4 a3, a2, a3
    l32i a2, a3, 0
    s32i a2, a12, 0x14
    l32i a2, a3, 16
    s32i a2, a1, 68                # SPI0 runtime divider
    l32i a2, a12, 0x08
    movi a3, 0xfe6f9c0f
    and a2, a2, a3
    movi a3, 0x2270                # octal command, address, data in/out
    or a2, a2, a3
    s32i a2, a12, 0x08
    l32i a2, a12, 0xe0
    movi a3, -32
    and a2, a2, a3
    addi a2, a2, 3                 # DDR, variable dummy, no byte swap
    s32i a2, a12, 0xe0
    l32i a2, a12, 0x3c
    movi a3, 2
    or a2, a2, a3
    s32i a2, a12, 0x3c
    memw

    # Read-only identification before touching the volatile mode register.
    opi 0x4040, 0, 8, 16, 0
    extui a6, a6, 0, 16
    s32i a6, a14, 8
    opi 0x4040, 2, 8, 16, 0
    l32i a2, a14, 8
    slli a3, a6, 16
    or a2, a2, a3
    s32i a2, a14, 8
    movi a15, 3                    # vendor, density or good-die bit
    extui a3, a2, 8, 5
    movi a4, 13                    # AP Memory
    beq a3, a4, .Lvendor_ok
    movi a4, 26                    # UnilC
    bne a3, a4, .Lrestore
.Lvendor_ok:
    extui a3, a2, 16, 3
    bnei a3, 3, .Lrestore          # 64 Mbit
    bbci a2, 23, .Lrestore
    movi a3, 0xffc0
    and a6, a2, a3
    addi a6, a6, 0x28              # fixed latency, RL=2, drive=0
    opi 0xc0c0, 0, 0, 16, 1
    opi 0x4040, 0, 8, 16, 0
    movi a15, 4                    # MR0 write/readback
    extui a2, a6, 0, 6
    movi a3, 0x28
    bne a2, a3, .Lrestore
    s16i a6, a14, 8
    movi a6, PROBE
    opi 0x8080, 0, 8, 32, 1
    opi 0x0000, 0, 18, 32, 0
    s32i a6, a14, 12
    movi a15, 5                    # raw CS1 write/read failed
    movi a2, PROBE
    bne a2, a6, .Lrestore
    movi a15, 0
.Lrestore:
    spi1_context 0
    bnez a15, .Lreturn

    # SPI0 controls only the PSRAM side of the cache interface here.
    l32i a2, a1, 68
    s32i a2, a13, 0x50
    movi a2, (7<<22)|(1<<21)|(1<<20)|(31<<14)|(17<<6)|0x39
    s32i a2, a13, 0x40
    movi a2, 0x1f<<18
    s32i a2, a13, 0x44
    movi a2, 0xf0000000
    s32i a2, a13, 0x48
    movi a2, 0xf0008080
    s32i a2, a13, 0x4c
    l32i a2, a13, 0xe4
    movi a3, -32
    and a2, a2, a3
    addi a2, a2, 3
    s32i a2, a13, 0xe4
    l32i a2, a13, 0x3c
    movi a3, 1                     # enable SPI0 requests from cache
    or a2, a2, a3
    s32i a2, a13, 0x3c
    memw

    # D-cache owns 32 KiB in upper SRAM2, above the linker DRAM limit.
    # Leave I-cache configuration and unrelated MMU entries alone.
    movi a2, 0x600c0048
    l32i a3, a2, 0
    movi a4, 12
    or a3, a3, a4
    s32i a3, a2, 0
    memw
    addi a3, a3, -8
    s32i a3, a2, 0
    memw
    movi a13, EXTMEM
    movi a2, 3
    s32i a2, a13, 4                # close D-buses during setup
    movi a2, 0xffffff
    s32i a2, a13, 0x148            # MMU table under software control
    movi a2, 0x600c1000
    l32i a3, a2, 4
    movi a4, ~0xf0
    and a3, a3, a4
    addi a3, a3, 0x20
    s32i a3, a2, 4
    l32i a3, a2, 0x14
    movi a4, ~0xc
    and a3, a3, a4
    addi a3, a3, 4
    s32i a3, a2, 0x14
    movi a2, 0
    s32i a2, a13, 0x4c             # no autoload
    movi a2, 8
    s32i a2, a13, 0                # 32 KiB, 32-byte lines, disabled
    memw
    movi a15, 6                    # D-cache invalidation timeout
    movi a2, 0
    movi a3, 0
    movi a4, 1
    call0 .Lsync
    beqz a2, .Lreturn

    movi a15, 7                    # MMU readback
    movi a2, PSRAM_MMU
    movi a3, 0x8000
    movi a4, 128
.Lmap:
    s32i a3, a2, 0
    memw
    l32i a5, a2, 0
    bne a3, a5, .Lunmap
    addi a3, a3, 1
    addi a2, a2, 4
    addi a4, a4, -1
    bnez a4, .Lmap

    movi a2, 9
    s32i a2, a13, 0
    movi a2, 0
    s32i a2, a13, 4                # both cores share this D-cache
    memw
    movi a15, 8                    # raw and cached paths must agree
    movi a2, PSRAM_BASE
    l32i a3, a2, 0
    s32i a3, a14, 12
    movi a4, PROBE
    bne a3, a4, .Lunmap

    # Test both ends of every 4 KiB region with address-dependent values.
    # Fill all 32 bytes on each end to expose burst, lane and alias faults.
    # Force data to the device and evict before checking each polarity.
    movi a12, 0xa55ac33c
.Lpolarity:
    movi a15, 9                    # maintenance timeout
    movi a11, 0                    # fill, then verify
.Lsweep:
    movi a2, PSRAM_BASE
    movi a3, PSRAM_END
    movi a4, 4096 - 32
.Lregion:
    movi a5, 8
.Lword:
    xor a6, a2, a12
    add a7, a2, a4
    xor a8, a7, a12
    beqz a11, .Lfill
    l32i a9, a2, 0
    bne a9, a6, .Lmismatch
    l32i a9, a7, 0
    bne a9, a8, .Lmismatch
    j .Lnext
.Lfill:
    s32i a6, a2, 0
    s32i a8, a7, 0
.Lnext:
    addi a2, a2, 4
    addi a5, a5, -1
    bnez a5, .Lword
    add a2, a2, a4
    bltu a2, a3, .Lregion
    bnez a11, .Lverified
    movi a2, 0
    movi a3, 0
    movi a4, 2                     # writeback all dirty lines
    call0 .Lsync
    beqz a2, .Lunmap
    movi a2, 0
    movi a3, 0
    movi a4, 1                     # invalidate all
    call0 .Lsync
    beqz a2, .Lunmap
    movi a11, 1
    j .Lsweep
.Lverified:
    movi a2, -1
    xor a12, a12, a2
    bgez a12, .Lpolarity
    movi a2, 1
    s32i a2, a14, 0
    movi a15, 0
    j .Lreturn
.Lmismatch:
    s32i a9, a14, 12
    movi a15, 10                   # sampled memory test
.Lunmap:
    movi a2, 3
    s32i a2, a13, 4
    movi a2, 8
    s32i a2, a13, 0
    memw
    movi a2, PSRAM_MMU
    movi a3, 0x4000                # invalid
    movi a4, 128
.Linvalidate:
    s32i a3, a2, 0
    addi a2, a2, 4
    addi a4, a4, -1
    bnez a4, .Linvalidate
    j .Lreturn
.Lspi_timeout:
    movi a15, 2                    # keep CS0 masked if SPI1 is stuck
.Lreturn:
    s32i a15, a14, 4
    memw
    movi a2, PSRAM_BASE
    movi a3, 0
    movnez a2, a3, a15
    l32i a0,  a1, 0
    l32i a12, a1, 4
    l32i a13, a1, 8
    l32i a14, a1, 12
    l32i a15, a1, 16
    addi a1, a1, 80
    ret

# psram_writeback(a2=start, a3=bytes) -> a2=1 on success, 0 on error.
# Require a valid, nonempty range. Round outwards to 32-byte cache lines.
.balign 4
.global psram_writeback
psram_writeback:
    movi a4, psram_status
    l32i a4, a4, 0
    beqz a4, .Lbad
    beqz a3, .Lbad
    movi a4, PSRAM_BASE
    bltu a2, a4, .Lbad
    movi a4, PSRAM_END
    bgeu a2, a4, .Lbad
    sub a4, a4, a2
    bltu a4, a3, .Lbad
    extui a4, a2, 0, 5
    sub a2, a2, a4
    add a3, a3, a4
    addi a3, a3, 31
    srli a3, a3, 5
    movi a4, 2
    j .Lsync
.Lbad:
    movi a2, 0
    ret

# Internal helper. a2 virtual start, a3 block count (0 for all lines),
# a4 operation bit. Retains a11 for the boot-time memory test.
.balign 4
.Lsync:
    memw
    movi a5, EXTMEM
    s32i a2, a5, 0x2c
    s32i a3, a5, 0x30
    s32i a4, a5, 0x28
    memw
    movi a6, 0x400000
.Lbusy:
    l32i a7, a5, 0x28
    bbsi a7, 3, .Ldone
    addi a6, a6, -1
    bnez a6, .Lbusy
    movi a2, 0
    ret
.Ldone:
    memw
    movi a2, 1
    ret
