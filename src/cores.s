/* ESP32-S3 APP CPU renderer. Both scanout planes stay in internal
 * RAM. The worker reads Free Play state via the shared D-cache.
 *
 * One request can be outstanding. CPU0 publishes an immutable lattice and
 * UI state, then samples the IMU while CPU1 draws. Wait before changing
 * either input or reading the counts produced by draw. MEMW on both sides
 * orders the payload relative to the aligned, shared request word.
 */
.include "layout.inc"
.equ CORE_CTRL,   0x600c0000      /* SYSTEM_CORE_1_CONTROL_0 and _1 */
.equ RTC_CNTL,    0x60008000
.equ CLOCK,       2
.equ RESET,       4
.equ RUNSTALL,    1
.equ DRAW_JOB,    1
.equ BOOT_JOB,    2
.equ MAX_CYCLES,  24000000        /* 100 ms at 240 MHz, 600 ms at 40 MHz */

.section .bss
.balign 16
.global core_status, rendered_frames
core_status:     .space 4         /* CPU0 owns this. 1 after handshake. */
rendered_frames: .space 4         /* CPU1 completions only, wraps at 2^32. */
.Lrequest:       .space 4         /* 0 = idle, DRAW_JOB or BOOT_JOB */
.balign 16
.space 4096
.Lstack_top:

.section .text
.global cores_init, render_submit, render_wait, cores_park, cores_resume
.balign 4
cores_init:
    /* The APP ROM waits for its entry address at CORE_CTRL + 4.
     * Hold reset with the clock running until the stale entry is gone.
     * See ESP-IDF v5.5.1, esp32s3 cpu_utility_ll.h and cpu_start.c. */
    movi    a2, CORE_CTRL
    movi    a3, CLOCK | RESET
    s32i    a3, a2, 0
    memw
    movi    a3, 0
    s32i    a3, a2, 4
    movi    a4, core_status
    s32i    a3, a4, 0
    movi    a4, .Lrequest
    movi    a5, BOOT_JOB
    s32i    a5, a4, 0

    /* Clear only APP's two RTC stall fields, C0 and C1. */
    movi    a6, RTC_CNTL
    l32i    a7, a6, 0
    movi    a8, -4
    and     a7, a7, a8
    s32i    a7, a6, 0
    l32i    a7, a6, 0xbc
    movi    a8, ~(0x3f << 20)
    and     a7, a7, a8
    s32i    a7, a6, 0xbc
    memw
    movi    a3, CLOCK
    s32i    a3, a2, 0
    memw
    movi    a3, .Lworker
    s32i    a3, a2, 4
    memw
    j       .Lpoll

.balign 4
render_submit:
    movi    a2, core_status
    l32i    a3, a2, 0
    beqz    a3, .Llocal
    movi    a2, .Lrequest
    movi    a3, DRAW_JOB
    memw
    s32i    a3, a2, 0
    memw
    ret
.Llocal:
    j       draw                  /* Tail call. CPU0 renders synchronously. */

.balign 4
render_wait:
    movi    a4, .Lrequest
    movi    a5, DRAW_JOB
.Lpoll:
    /* CPU0's own cycle counter avoids a dependency on the shared timer.
     * Unsigned elapsed cycles handle a CCOUNT wrap during the wait. */
    rsr.ccount a6
    movi    a7, MAX_CYCLES
.Lpending:
    l32i    a8, a4, 0
    beqz    a8, .Lcomplete
    rsr.ccount a9
    sub     a9, a9, a6
    bltu    a9, a7, .Lpending

    /* No reply. Stop the worker before CPU0 touches its outputs, even if
     * the timeout happened in the middle of a draw. A missed boot has
     * no frame to retry. Keep the secondary in reset until a fresh boot. */
    movi    a2, CORE_CTRL
    movi    a3, CLOCK | RESET
    s32i    a3, a2, 0
    memw
    l32i    a3, a2, 0
    movi    a3, 0
    s32i    a3, a2, 4
    movi    a6, RESET
    s32i    a6, a2, 0
    memw
    movi    a6, core_status
    s32i    a3, a6, 0
    s32i    a3, a4, 0
    memw
    beqi    a5, DRAW_JOB, .Llocal
    ret
.Lcomplete:
    memw
    bnei    a5, BOOT_JOB, 1f
    movi    a2, core_status
    movi    a3, 1
    s32i    a3, a2, 0
    memw
1:  ret

/* Sleep only after render_wait. RUNSTALL preserves the idle worker and
 * its stack. No submissions are allowed between park and resume. */
.balign 4
cores_park:
    movi    a3, CLOCK | RUNSTALL
    j       .Lcontrol
.balign 4
cores_resume:
    movi    a3, CLOCK
.Lcontrol:
    movi    a2, core_status
    l32i    a2, a2, 0
    beqz    a2, 1f
    movi    a2, CORE_CTRL
    s32i    a3, a2, 0
    memw
1:  ret

.balign 4
.Lworker:
    /* The ROM enters via CALLX8. This entry never returns. Select call0
     * execution with window exceptions off and interrupts masked. */
    movi    a2, 15
    wsr.ps  a2
    rsync
    movi    a1, .Lstack_top
    movi    a2, CORE_CTRL
    movi    a3, 0
    s32i    a3, a2, 4             /* No stale entry on a core reset. */
    movi    a12, .Lrequest
    movi    a13, rendered_frames
    j       .Lack
.Lidle:
    /* Back off between polls to leave SRAM bandwidth for CPU0 and GDMA. */
    movi    a2, 128
1:  addi    a2, a2, -1
    bnez    a2, 1b
    l32i    a2, a12, 0
    bnei    a2, DRAW_JOB, .Lidle
    memw
    rsr.ccount a14
    call0   draw
    rsr.ccount a3
    sub     a3, a3, a14
    movi    a2, state
    s32i    a3, a2, WORK1
    l32i    a2, a13, 0
    addi    a2, a2, 1
    s32i    a2, a13, 0
.Lack:
    movi    a2, 0
    memw
    s32i    a2, a12, 0
    memw
    j       .Lidle
