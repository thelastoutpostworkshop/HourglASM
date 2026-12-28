# HourglASM

A tilt-controlled hourglass for the [Waveshare ESP32-S3-LCD-3.16](https://docs.waveshare.com/ESP32-S3-LCD-3.16). Two Xtensa LX7 cores simulate and draw 2,764 grains of sand. All firmware after the chip's boot ROM is handwritten assembly. The display, motion sensor, timer and power controls use peripheral registers directly.

| Sahara | Arctic | Volcano | Cyberpunk | Cosmic | Radioactive |
|:---:|:---:|:---:|:---:|:---:|:---:|
| ![Gold sand in brass](docs/hourglasm.png) | ![Ice-blue sand](docs/arctic.png) | ![Orange embers](docs/volcano.png) | ![Pink sand in neon trim](docs/cyberpunk.png) | ![Purple sand and stars](docs/cosmic.png) | ![Lime sand](docs/radioactive.png) |

These images come from the board's RGB565 framebuffer. A capture build held the same pile in place while cycling the six themes.

## Controls

The hourglass starts with a one-minute run in Sahara. Use the side button marked **BOOT** while the program is running.

| Action | Result |
| --- | --- |
| Tap once | Change theme after the 350 ms double-tap window. |
| Double-tap | Select the next duration and start a fresh run. The cycle is 30 seconds, 1, 3, 5, 10 and 15 minutes. |
| Hold for about 1 second, then release | Pause or resume. Two bars appear beside the clock while paused. |
| Hold for at least 2.5 seconds, then release | Sleep with the display blank. Tap BOOT to wake and continue. |
| Tilt sideways | Sand slides toward the lower side of the glass. |
| Turn the running glass upside down | Refill the upper chamber, restart the chosen timer and rotate the digits. |
| Shake twice in quick succession | Scatter the sand inside the chambers. |
| Lay flat | Run a repeating tabletop demo. After the sand settles at zero the flow reverses automatically. |

**The top readout is minutes and seconds.** The glass glows at zero. The clock keeps time while tilted, so physical grains may finish settling later. Pause and sleep stop the clock. The lower readout estimates the voltage on the battery connector. USB power can drive this line even without a battery. If no stable reading is available, the theme name appears instead. Reset restores the defaults.

## Build and run

Use PowerShell, GNU `xtensa-esp32s3-elf` binutils and [esptool 5.x](https://docs.espressif.com/projects/esptool/en/latest/esp32s3/installation.html). The build looks on PATH, then in common Espressif and PlatformIO installation directories. Set `XTENSA_BIN` to the toolchain's bin directory to override detection. No Arduino core, C runtime, RTOS or graphics library is linked.

Connect the board's native USB-C port, release BOOT, and close any other serial monitor. Run a command from the repository root, substituting your port for COM14.

| Command | Effect |
| --- | --- |
| `.\build.ps1` | Assemble, link and package `build/hourglasm.bin` without connecting to the board. |
| `.\build.ps1 -Port COM14` | Reset and run from RAM. Press RST to return to the installed firmware. |
| `.\build.ps1 -Check -Port COM14` | Run the separate test image in RAM and report the result. Press RST after the test. |
| `.\build.ps1 -Flash -Port COM14` | Install HourglASM and restart it from flash. |

**Flashing replaces the installed boot firmware.** This build targets the 16 MB ESP32-S3 board with its standard unencrypted boot configuration. The ROM reads the image at offset `0x0` and loads the same two SRAM segments used by the RAM build. The script writes only the image's flash sectors. There is no partition table or separate second-stage bootloader in this project. Reinstalling a different application may require its complete bootloader and partition layout.

If the loader cannot connect, hold BOOT, tap RST, release BOOT and retry. Check the port again if the operating system assigns a new number.

## Inside the firmware

- **Startup and timing** · [main.s](src/main.s), [timer.s](src/timer.s), [ram.ld](ram.ld). The boot entry sets up a stack, takes over from the ROM's boot watchdogs and clears BSS. SYSTIMER tracks elapsed milliseconds with fractional carry across 32-bit counter wraps. The neck admits up to `floor(elapsed_ms × 2764 / duration_ms)` grains in total.
- **Movement** · [imu.s](src/imu.s), [motion.s](src/motion.s), [sand.s](src/sand.s). Filtered acceleration sets the gravity direction. A phase accumulator distributes diagonal steps. Two rapid impulses trigger scattering. Sweeps travel uphill and alternate their scan direction to avoid favoring one side. Per-grain velocity below the neck, theme-dependent friction and impacts produce free fall, slides and glints.
- **Rendering** · [cores.s](src/cores.s), [glass.s](src/glass.s), [hud.s](src/hud.s), [palettes.inc](src/palettes.inc). Core 0 updates the simulation and samples the next accelerometer reading while core 1 renders. A shared request word and memory barriers protect the grid during each draw. If the worker fails to respond, core 0 can draw locally.
- **Display** · [panel.s](src/panel.s), [rgb.s](src/rgb.s). GPIO0 doubles as BOOT and LCD chip select. The driver uses open drain and releases the pin after setup. A 320 × 205 RGB565 buffer takes 131,200 bytes. DMA reads every row four times to fill the 320 × 820 LCD at about 46 Hz. Each physics cell covers 4 × 4 pixels. The simulation rate can be lower than the scan rate.
- **Power and input** · [controls.s](src/controls.s), [power.s](src/power.s). ADC1 samples GPIO4 with factory trim and the board's 2:1 divider. Sleep parks core 1, stops LCD and DMA, dims the backlight and idles core 0 with `WAITI` until a BOOT interrupt. RAM and USB remain powered. This mode preserves the running state and does not enter deep sleep.

## Verification

[tests/scenarios.s](tests/scenarios.s) uses synthetic timer values, button samples and accelerometer readings on the actual processor. It checks all presets, counter rollover, pause, reversal, shake, tilt, gravity direction, grain conservation, the closed neck and the second core. The script translates failing hexadecimal IDs to the decimal numbers in the assembly.

To inspect a normal build, open USB Serial/JTAG at 115200. [serial.s](src/serial.s) alternates two reports. All fields are hexadecimal.

```text
HG f=0001 n=0ACC t=0ACC i=05 d=03 v=01 c=01 r=0002
UI p=01 s=003C b=1072 h=00 z=00 e=00 k=0000 g=0017 a=50
```

- `HG` reports simulation frame, total grains, upper grains, IMU ID, DMA events, VSYNC, worker status and frames drawn by core 1. Expect `n=0ACC`, `i=05`, `d=03`, `v=01`, `c=01` and a growing `r`.
- `UI` reports preset index, seconds left, battery millivolts, theme, paused, finished, shake count, grains released and signed gravity stride. The stride is `50` down, `B0` up, `01` right or `FF` left.

## Firmware size

| Milestone | Image bytes | Code bytes | Initialized data | BSS |
| --- | ---: | ---: | ---: | ---: |
| [First RAM prototype](https://github.com/thelastoutpostworkshop/HourglASM/commit/4331c8e) | 3,088 | 2,380 | 620 | 157,488 |
| Dual-core timer with flash boot | 13,840 | 6,668 | 7,096 | 195,652 |

The image includes its header and checksum. BSS is allocated in SRAM at startup. Both builds leave PSRAM unused.

## References

[Board schematics](https://docs.waveshare.com/ESP32-S3-LCD-3.16/Resources-And-Documents) · [Factory pin assignments](https://github.com/waveshareteam/ESP32-S3-LCD-3.16/blob/main/examples/factory/main/user_config.h) · [QMI8658A datasheet](https://files.waveshare.com/wiki/common/QMI8658A_Datasheet_Rev_A.pdf) · [ESP32-S3 register definitions](https://github.com/espressif/esp-idf/tree/v5.5.1/components/soc/esp32s3/register/soc) · [ROM startup](https://docs.espressif.com/projects/esp-idf/en/stable/esp32s3/api-guides/startup.html)

[MIT license](LICENSE)
