/* One lattice cell covers four RGB565 pixels on four repeated lines. */
.equ COLS,         80
.equ ROWS,        205
.equ MID,        ROWS / 2
.equ CELLS,      COLS * ROWS
.equ EMPTY,         0
.equ LAST_GRAIN,    8

/* Shared, word-aligned telemetry layout. */
.equ FRAME,         0
.equ TOTAL,         4
.equ UPPER,         8
.equ AX,           12
.equ AY,           16
.equ AZ,           20
.equ IMU_ID,       24
.equ DMA_RAW,      28
.equ VSYNC,        32
.equ PALETTE,      36

/* Simulation and UI. All intervals use SYSTIMER ticks unless labelled. */
.equ REMAIN,      40             /* whole seconds, rounded up */
.equ BATTERY,     44             /* millivolts, zero if unavailable */
.equ PAUSED,       48
.equ FINISHED,     52
.equ ORIENT,      56             /* direction of the timed run (+/-COLS) */
.equ HUD_FLIP,    60             /* rotate digits with a physical flip */
.equ PRESET,       64
.equ TIME_MS,      68
.equ LENGTH_MS,    72
.equ SUB_MS,       76
.equ LAST_TICK,    80
.equ TARGET,      84             /* grains due at the neck so far */
.equ RELEASED,     88
.equ FLOW,        92             /* main gravity stride */
.equ LEAN,        96             /* transverse offset sign */
.equ FLAT,        100
.equ SHAKE,       104
.equ SHAKES,      108
.equ REST_MS,     112
.equ CHANGED,    116             /* # particles moved in last tick */
.equ GRAIN_COUNT, 2764
/* Preferences. Only the first eight controls are journalled. */
.equ MODE,        120          /* 0 timer, 1 free play */
.equ MATERIAL,    124
.equ BRIGHT,      128
.equ SAVER_ID,    132
.equ TIMEOUT,     136
.equ AUTO_DIM,    140
.equ SCREEN,      144          /* 0 glass, 1 menu, 2 stats, 3 about, 4 saver */
.equ CURSOR,      148
.equ IDLE_MS,     152
.equ EPOCH,       156
.equ SAVE_DIRTY,  160
.equ SAVED,       164
.equ DIMMED,      168
.equ AVG1,        172
.equ RATE,        180
.equ LOAD0,       184
.equ LOAD1,       188
.equ WORK1,       192
.equ HIRES,       196
.equ OLD_MAT,     200
.equ FAST,        204
.equ MENU_STATE,  208
.equ IDLE_FRAC,   212
.equ CHANGED_AT,  216
.equ GESTURE,     220
.equ AVG_FPS,     224
.equ AVG0,        228
.equ ACTIVITY,    232
.equ PREVIEW,     236
.equ RESTART,     240
.equ WORK0,       244
.equ LAST_IDLE,   248
.equ GRID,        252          /* Active fine grid */
.equ BACKDROP,    256          /* Coarse outline + lighting bands */
.equ CANVAS,      260          /* Drawing target before fine composition */
.equ UI_KEY,      264          /* Last complete page, 0 outside the UI */
.equ UI_FRAME,    268          /* Diagnostics refresh reference */
.equ PAGE_PALETTE, 272         /* RGB565 pair table for a completed page, or 0 */
.equ STATE_SIZE,  276
.equ FINE_WIDTH,  COLS * 2
.equ FINE_SIZE,   CELLS * 4
.equ EXT_GRID,    0x3c800000
.equ EXT_GLASS,   0x3c820000
.equ EXT_CANVAS,  0x3c830000
.equ MENU_COUNT,   12
.equ MAT_COUNT,     7
.equ THEME_COUNT,    6
.equ PRESET_COUNT,    6
.equ TICKS_MS,  16000
