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

/* Simulation and UI. All intervals use SYSTIMER ticks unless labelled. */
.equ REMAIN,      40             /* whole seconds, rounded up */
.equ BATTERY,     44             /* millivolts, zero if unavailable */
.equ PAUSED,      48
.equ FINISHED,    52
.equ ORIENT,      56             /* direction of the timed run (+/-COLS) */
.equ HUD_FLIP,    60             /* rotate digits with a physical flip */
.equ PRESET,      64
.equ TIME_MS,     68
.equ LENGTH_MS,   72
.equ SUB_MS,      76
.equ LAST_TICK,   80
.equ TARGET,      84             /* grains due at the neck so far */
.equ RELEASED,    88
.equ FLOW,        92             /* main gravity stride */
.equ LEAN,        96             /* transverse offset sign */
.equ FLAT,       100
.equ SHAKE,      104
.equ SHAKES,     108
.equ REST_MS,    112
.equ CHANGED,    116             /* # particles moved in last tick */
.equ GRAIN_COUNT, 2764
.equ STATE_SIZE, 120
.equ THEME_COUNT, 6
.equ PRESET_COUNT, 6
.equ TICKS_MS, 16000
