# HourglASM v0.5

[![Buy Me a Coffee](https://img.shields.io/badge/Buy_Me_a_Coffee-FFDD00?logo=buymeacoffee&logoColor=black)](https://www.buymeacoffee.com/thelastoutpostworkshop) [![Donate via PayPal](https://img.shields.io/badge/Donate_via_PayPal-003087?logo=paypal&logoColor=white)](https://www.paypal.com/donate/?hosted_button_id=GF3QFYJ2BX9SA)

A digital hourglass and particle playground for the [Waveshare ESP32-S3-LCD-3.16](https://docs.waveshare.com/ESP32-S3-LCD-3.16). Turn the board to pour sand, tilt it to navigate, or leave it on a desk as a miniature graphics display. Both ESP32-S3 cores run handwritten Xtensa assembly.

| Timer | Free Play | Settings | Diagnostics | About |
|:---:|:---:|:---:|:---:|:---:|
| ![Timed hourglass](docs/hourglasm.png) | ![Fine sand passing through the neck](docs/free.png) | ![Settings with Digital Rain selected](docs/settings.png) | ![Processor and motion readings](docs/system.png) | ![About HourglASM](docs/about.png) |

| Milestone | Features |
| --- | --- |
| v0.3 | Tilt menu, persistent preferences, Free Play, brightness, idle dimming and diagnostics |
| v0.4 | Fine particle grid, seven materials, animated themes and completion effects |
| v0.5 | Seven screensavers, 3D wireframe rendering, PSRAM and dual-core performance improvements |

## Try it

The first boot starts a one-minute Sahara timer. Hold **BOOT** until **Menu** appears, then release. Tap the highlighted **Mode** row to select **Free Play**. Hold until **Exit** and release. Tilt the board upright and double-tap to change material.

| BOOT gesture | Timer | Free Play | Settings |
| --- | --- | --- | --- |
| Tap once | Next theme | Next theme | Change the highlighted value or open a page |
| Double-tap | Next duration and fresh timer | Next material in place | Move down one row |
| Hold 0.7 to 1.45 seconds | Pause or resume | Pause or resume | Save and exit |
| Hold 1.45 to 2.5 seconds | Open settings | Open settings | Save and exit |
| Hold 2.5 seconds or longer | Sleep | Sleep | Sleep |

Actions take effect on release. A single tap waits 350 ms for a possible second tap. Tap BOOT to wake from sleep. In settings, tilt the board left or right, then return to center to arm the next step. The selected row wraps around at either end. Tap to return from Diagnostics, About, or a saver preview. Selecting **Save & exit** also closes settings.

### Timer

The six presets are 30 seconds and 1, 3, 5, 10 or 15 minutes. The top plate shows minutes and seconds. Turning the running glass upside down refills the upper chamber, restarts the timer and rotates the digits. Laying it flat enables tabletop operation. Flow then reverses after the last grain settles. Two quick shakes scatter the sand inside each chamber.

The countdown continues when the glass is sideways, so the sand can finish settling after zero. The glass pulses and fireworks mark the deadline. Pause, sleep and the settings pages suspend the countdown. The lower plate shows the battery connector voltage or the theme name when no reading is available. USB power can drive this line even without a battery.

### Free Play

Each grain occupies **2 × 2 pixels**. The 160 × 410 grid holds **11,056 particles** with individual X and Y velocities. The neck is open in both directions. A flip redirects the existing pile. Shake to impart momentum, or balance the board flat to remove the gravity component in the plane of the display.

| Material | Motion |
| --- | --- |
| Sand | Settles in slopes, with staggered slides along exposed edges |
| Water | Spreads sideways when blocked and levels the surface |
| Oil | Spreads more slowly with a lower terminal velocity |
| Mercury | Favors compact pools by restraining exposed particles |
| Balls | Rebounds on impact and loses speed with each bounce |
| Zero G | Drifts and reflects without gravity, with a new impulse on shake |
| Snow | Falls slowly with a varying crosswind |

These are lattice simulations with stylized material behavior. Timer uses its own 80 × 205 grid of 2,764 grains and a metered neck. Switching modes starts a fresh pile. A theme or material change preserves the active pile.

### Themes

| Sahara | Arctic | Volcano | Cyberpunk | Cosmic | Radioactive |
|:---:|:---:|:---:|:---:|:---:|:---:|
| ![Gold sand in brass](docs/hourglasm.png) | ![Ice-blue sand](docs/arctic.png) | ![Orange embers](docs/volcano.png) | ![Pink sand in neon trim](docs/cyberpunk.png) | ![Purple sand and stars](docs/cosmic.png) | ![Lime sand](docs/radioactive.png) |

The six palettes add drifting dust and sunlight, snow and frost, embers and lava shimmer, neon scans and sparks, a galaxy with shooting stars, or glowing bubbles and fumes. The screenshots are RGB565 framebuffer captures from a RAM build on the board.

### Screensavers and power

| Digital Rain | Cube | Starfield | Plasma | Fire | Lava Lamp | Life |
|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| ![Falling glyphs](docs/rain.png) | ![Rotating wireframe](docs/cube.png) | ![Starfield](docs/warp.png) | ![Color waves](docs/plasma.png) | ![Pixel fire](docs/fire.png) | ![Lava lamp](docs/lava.png) | ![Conway's Game of Life](docs/life.png) |

To try **Digital Rain**, highlight **Saver** in Settings. Tap BOOT once per choice, waiting for the name to change between taps. Digital Rain follows **Life** and was called **GLYPHS** in earlier builds. Select **Preview** to watch the falling letters and numbers. Tap once to return, then choose **Save & exit** to keep your selection.

**After** sets the idle delay to off, 15 seconds, 30 seconds, 1 minute, 2 minutes or 5 minutes. Automatic playback is available in Free Play and while a timer is paused or finished. Move the board or tap BOOT to return. An active countdown stays visible.

**Brightness** steps from 10% to 100%. **Auto dim** reduces the selected output to 30% of its normal level after 12 seconds of inactivity in those same modes. This feature uses motion and button activity. Manual sleep stops the LCD and DMA, parks core 1 and waits for the BOOT interrupt on core 0. USB and RAM stay powered.

## Build and run

Use PowerShell, GNU `xtensa-esp32s3-elf` binutils and [esptool 5.x](https://docs.espressif.com/projects/esptool/en/latest/esp32s3/installation.html). The build looks on PATH, then in common Espressif and PlatformIO installation directories. Set `XTENSA_BIN` to the toolchain's bin directory to override detection. No Arduino core, C runtime, RTOS or graphics library is linked.

Connect the board's native USB-C port, release BOOT, and close any other serial monitor. Run a command from the repository root, substituting your port for COM14.

| Command | Effect |
| --- | --- |
| `.\build.ps1` | Assemble, link and package `build/hourglasm.bin` without connecting to the board. |
| `.\build.ps1 -Port COM14` | Reset and run from RAM. Press RST to return to the installed firmware. |
| `.\build.ps1 -Check -Port COM14` | Run the separate test image in RAM and report the result. Press RST after the test. |
| `.\build.ps1 -InstallImage` | Build `build/hourglasm-flash.bin` with persistence enabled, without connecting. |
| `.\build.ps1 -Flash -Port COM14` | Install HourglASM and restart it from flash. |

**Flashing replaces the installed boot firmware.** This build targets the 16 MB ESP32-S3 board with its standard unencrypted boot configuration. The ROM reads the image at offset `0x0` and loads the code and data segments into internal SRAM. The script writes only the image's flash sectors. There is no partition table or separate second-stage bootloader in this project. Reinstalling a different application may require its complete bootloader and partition layout.

If the loader cannot connect, hold BOOT, tap RST, release BOOT and retry. Check the port again if the operating system assigns a new number.

## Saved preferences

Only the installed build accesses the settings journal. The RAM and test builds always use defaults and leave flash untouched. Settings are saved on menu exit, before sleep, or four seconds after the last shortcut change. The journal stores mode, theme, material, duration, brightness, auto dim, saver and idle delay. It does not save the running countdown or grain positions.

The standalone image reserves the first 64 KiB for firmware and the final two 4 KiB sectors of the 16 MiB flash for preferences (`0xFFE000` and `0xFFF000`). [settings.s](src/settings.s) validates the flash capacity and installed image header, writes a 32-byte record with CRC32 and a separate commit word, then verifies the result. It skips unchanged preferences. Unknown data in either sector blocks writes. If an interrupted write leaves unrecognizable data, the last valid record can still load.

## Inside the firmware

- [main.s](src/main.s), [clock.s](src/clock.s) and [ram.ld](ram.ld) handle direct ROM startup, watchdogs, SRAM layout and clock selection. A guarded switch uses the existing PLL at 160 MHz after verifying its configuration. It falls back to the boot clock if the checks fail. SYSTIMER supplies the independent 16 MHz timebase.
- [timer.s](src/timer.s), [motion.s](src/motion.s) and [sand.s](src/sand.s) implement the timer and filtered gravity. The gate admits at most `floor(elapsed_ms × 2764 / duration_ms)` grains. Clock arithmetic retains fractional milliseconds across counter wraps.
- [fine.s](src/fine.s) uses a 65,600-byte grid in PSRAM. A one-bit sweep tag prevents processing a particle twice. The CPU checks each intervening cell along a trajectory to avoid crossing the wall at speed.
- [cores.s](src/cores.s), [glass.s](src/glass.s), [effects.s](src/effects.s) and [savers.s](src/savers.s) handle rendering. CPU0 samples the [IMU](src/imu.s) while CPU1 draws. A memory barrier protects the frame handoff. CPU0 can draw locally if the worker fails to respond.
- [panel.s](src/panel.s), [rgb.s](src/rgb.s) and [psram.s](src/psram.s) drive the 320 × 820 panel at roughly 46 Hz. Timer reads each row of a 320 × 205 RGB565 buffer four times. Free Play interleaves a second 131,200-byte buffer and repeats each row twice. Both display buffers stay in internal SRAM to keep scanout steady. The second buffer doubles as Timer's physics workspace. Free Play moves its simulation and intermediate drawing into PSRAM after a startup probe samples locations across 8 MiB. If mapping fails, the renderer uses the second buffer as scratch space and merges the two subrows for display.
- [controls.s](src/controls.s), [ui.s](src/ui.s), [hud.s](src/hud.s), [brightness.s](src/brightness.s) and [power.s](src/power.s) handle the button, menu, readouts, backlight PWM, ADC and sleep. GPIO0 doubles as LCD chip select and BOOT.
- Settings and About redraw only when their contents change. Diagnostics refreshes every six frames. For the menu and Digital Rain, CPU1 draws a 160 × 205 indexed page in 32,800 bytes of the unused second display plane. Near the end of the LCD scan, CPU0 expands the finished page into the live buffer in row order. This keeps the intermediate clear operation off the LCD.
- The [proportional font](src/font.inc) uses two physical pixels per column and four scanlines per row. Digital Rain and the theme and material labels share the same glyphs. The countdown and battery voltage keep their fixed-width digits.

## Verification

[tests/scenarios.s](tests/scenarios.s) runs on the processor using synthetic time, accelerometer and button samples. It exercises all presets, counter wrap, the closed gate, shake and inversion, gesture boundaries, menu navigation, all seven saver animations, both cores, PSRAM writeback and grain conservation across materials. It also checks all 820 LCD scanout addresses, idle dimming, motion wake and the display fallback without PSRAM. The menu checks step through every row twice, select Digital Rain from Life, verify that both menu and rain frames stay offscreen until presentation, and report the longest page copy in microseconds. Keep BOOT released throughout the test. The script translates a failing hexadecimal ID to the decimal number used in the assembly.

**Diagnostics** shows the current screen's frame rate and per-core work as percentages of frame time, excluding pacing spins and the worker wait. It also displays the last glass particle count, acceleration in milligravity, statically reserved SRAM including stacks, detected PSRAM and battery voltage. The firmware uses no heap. On the test board, Timer reached about 46 fps and Free Play with sand ran at about 32 fps. The display refresh rate is independent of simulation speed.

Open USB Serial/JTAG at 115200 to read [serial.s](src/serial.s) reports. All fields are hexadecimal.

```text
HG f=0001 n=0ACC t=0ACC i=05 d=03 v=01 c=01 r=0002
UI p=01 s=003C b=1072 h=00 z=00 e=00 k=0000 g=0017 a=50
FX m=00 u=00 l=08 x=00 f=2E a=0D b=0A p=01 w=00 q=01
```

- `BT` appears once at startup. It records the clock check result (`e=0000` means success), CPU and system clock registers, memory bus dividers and power configuration.
- `HG` reports simulation frame, total grains, upper grains, IMU ID, DMA events, VSYNC, worker status and frames drawn by core 1. Expect `n=0ACC` in Timer or `n=2B30` in Free Play, `i=05`, `d=03`, `v=01`, `c=01` and a growing `r`.
- `UI` reports preset index, seconds left, battery millivolts, theme, paused, finished, shake count, grains released and signed gravity stride. The stride is `50` down, `B0` up, `01` right or `FF` left.
- `FX` reports mode, material, brightness step, screen, FPS, CPU0 and CPU1 work percentages, PSRAM online, successful settings load or last save, and verified fast clock.

## Firmware size

| Milestone | Image bytes | Code bytes | Initialized data | BSS |
| --- | ---: | ---: | ---: | ---: |
| [First RAM prototype](https://github.com/thelastoutpostworkshop/HourglASM/commit/4331c8e) | 3,088 | 2,380 | 620 | 157,488 |
| Dual-core timer with flash boot | 13,840 | 6,668 | 7,096 | 195,652 |
| v0.5 installed image | 27,056 | 17,932 | 9,044 | 286,592 |

The installed image uses about 41% of the 64 KiB target, including its header and checksum. BSS is allocated at startup. The build enforces a 65,536-byte image limit.

## References

[Board schematics](https://docs.waveshare.com/ESP32-S3-LCD-3.16/Resources-And-Documents) · [Factory pin assignments](https://github.com/waveshareteam/ESP32-S3-LCD-3.16/blob/main/examples/factory/main/user_config.h) · [QMI8658A datasheet](https://files.waveshare.com/wiki/common/QMI8658A_Datasheet_Rev_A.pdf) · [ESP32-S3 register definitions](https://github.com/espressif/esp-idf/tree/v5.5.1/components/soc/esp32s3/register/soc) · [ROM startup](https://docs.espressif.com/projects/esp-idf/en/stable/esp32s3/api-guides/startup.html)

[MIT license](LICENSE)
