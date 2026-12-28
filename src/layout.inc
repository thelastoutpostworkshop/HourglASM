/* One lattice cell covers four RGB565 pixels on four repeated lines. */
.equ COLS,       80
.equ ROWS,       205
.equ MID,        ROWS / 2
.equ CELLS,      COLS * ROWS
.equ EMPTY,      0
.equ LAST_GRAIN, 8

/* Shared, word-aligned telemetry layout. */
.equ FRAME,     0
.equ TOTAL,     4
.equ UPPER,     8
.equ AX,       12
.equ AY,       16
.equ AZ,       20
.equ IMU_ID,   24
.equ DMA_RAW,  28
.equ VSYNC,    32
.equ PALETTE,  36
.equ STATE_SIZE, 40
