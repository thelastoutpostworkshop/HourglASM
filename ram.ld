/* ESP32-S3, executed by the ROM loader via esptool load-ram.
 * The instruction and data buses alias the same SRAM at a 0x6f0000 offset.
 * The ROM's USB/download buffers begin at 0x3fcd7e00. */
ENTRY(_start)
MEMORY
{
    iram (rx) : ORIGIN = 0x40380000, LENGTH = 32K
    dram (rw) : ORIGIN = 0x3fc98000, LENGTH = 240K
}
SECTIONS
{
    .text : ALIGN(4) {
        *(.literal .literal.* .text .text.*)
        . = ALIGN(4);
    } > iram
    .data : ALIGN(4) {
        *(.rodata .rodata.* .data .data.*)
        . = ALIGN(4);
    } > dram
    .bss (NOLOAD) : ALIGN(64) {
        _bss_start = .;
        *(.bss .bss.* COMMON)
        . = ALIGN(4);
        _bss_end = .;
    } > dram
    _stack_top = ORIGIN(dram) + LENGTH(dram);
    ASSERT(_bss_end <= _stack_top - 4096, "Less than 4 KiB of stack")
    ASSERT(ORIGIN(iram) + LENGTH(iram) - 0x6f0000 <= ORIGIN(dram), "IRAM overlaps DRAM")
}
