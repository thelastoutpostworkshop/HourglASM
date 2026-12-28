# HourglASM

<img align="right" src="docs/hourglasm.png" width="160" height="410" alt="Captured LCD frame showing amber grains falling through the glass">

A digital hourglass for the [Waveshare ESP32-S3-LCD-3.16](https://docs.waveshare.com/ESP32-S3-LCD-3.16). All code running on the board is handwritten Xtensa LX7 assembly after the ESP32-S3's built-in ROM loader transfers control.

**Turn it over** to reverse the flow. Tilt it sideways and the sand settles against the glass. Press **BOOT** while it runs to cycle between amber, lagoon and rose.

**Lay it flat** for a looping tabletop demo. The hourglass reverses after the last grains settle. With the board level, the upper chamber takes about a minute to empty. Moving the board changes the timing.

There are 2,764 grains. Each grain keeps its own shade as it moves. The image on the right is a capture of the board's RGB565 framebuffer in tabletop mode.

<br clear="right">

## Run from RAM

Use the board's native USB-C connection. The build needs PowerShell, the GNU `xtensa-esp32s3-elf` binutils and [esptool 5.x](https://docs.espressif.com/projects/esptool/en/latest/esp32s3/installation.html). The script looks for the assembler on PATH, then in the usual Espressif and PlatformIO tool directories. You can also set `XTENSA_BIN` to the directory containing the assembler and linker.

From the repository root, build without touching the board.

```powershell
.\build.ps1
```

To build and run, close any serial monitor, release BOOT, and substitute your board's port for COM14.

```powershell
.\build.ps1 -Port COM14
```

This resets the board and runs `build/hourglasm.bin` from SRAM via [esptool load-ram](https://docs.espressif.com/projects/esptool/en/latest/esp32s3/esptool/advanced-commands.html#load-a-binary-to-ram-load-ram). Flash stays untouched. Press RST with BOOT released to return to the installed firmware. The RAM image is intended for the download ROM. Do not write it to flash.

If the loader cannot connect, hold BOOT, tap RST, release BOOT and retry. Check the port again if Windows assigns a new number.

## How it works

The ROM enters [main.s](src/main.s) on one core. Startup sets up the stack, clears BSS and configures the panel and sensor. The firmware uses the `call0` convention and directly accesses peripheral registers. PowerShell runs only on the host. No C runtime, Arduino core, RTOS or graphics library is linked.

| Source | Role |
| --- | --- |
| [ram.ld](ram.ld) | Separates code and data in the shared SRAM and reserves space for the ROM loader and stack. |
| [panel.s](src/panel.s) | Sends 9-bit ST7701 commands. GPIO0 doubles as BOOT, so chip select uses open drain and returns to input after setup. |
| [rgb.s](src/rgb.s) | Routes the RGB565 bus and drives LCD_CAM from the 40 MHz crystal through a circular GDMA descriptor list. |
| [imu.s](src/imu.s) | Reads the QMI8658 over software I²C on GPIO7 and GPIO15. An unavailable sensor falls back to tabletop mode. |
| [sand.s](src/sand.s) | Sweeps from the floor up, reversing direction on each row. A grain can move once per tick. |
| [glass.s](src/glass.s) | Builds the glass and frame, seeds the sand, renders the palette and counts grains. |
| [layout.inc](src/layout.inc) and [serial.s](src/serial.s) | Define the grid and report live diagnostics over USB Serial/JTAG. |

A full 320 × 820 RGB565 frame needs 524,800 bytes. The firmware stores 320 × 205 pixels in 131,200 bytes. Four consecutive DMA descriptors read the same row, so an 80 × 205 physics grid produces square 4 × 4 grains across the whole screen. The LCD refreshes at about 46 Hz. The simulation uses the same nominal period and a single shared framebuffer. PSRAM stays unused.

## Hardware check

Open a USB serial monitor at 115200 after loading. Every 32 simulation steps the firmware sends one line with hexadecimal values.

```text
HG f=0001 n=0ACC t=0ACA xyz=0219,FEFF,BF10 i=05 d=03 v=01
```

- `f` is the low 16 bits of the simulation tick. `n` should stay at `0ACC` (2,764 grains). `t` counts grains above the middle row.
- `xyz` contains signed 16-bit accelerometer samples at 16,384 counts per g. `i=05` means the QMI8658 responded and was configured.
- `d=03` indicates DMA descriptor and frame completion. `v=01` indicates VSYNC. Each report clears those event flags for the next interval.

For a quick regression check, leave the board flat and watch `t` fall to zero and then rise again while `n` stays constant. Turn it upright and sideways to verify gravity, then press BOOT three times to check all three palettes.

## Hardware references

- [Waveshare schematics and panel documentation](https://docs.waveshare.com/ESP32-S3-LCD-3.16/Resources-And-Documents) and [factory pin assignments](https://github.com/waveshareteam/ESP32-S3-LCD-3.16/blob/main/examples/factory/main/user_config.h)
- [QMI8658A datasheet](https://files.waveshare.com/wiki/common/QMI8658A_Datasheet_Rev_A.pdf)
- [ESP32-S3 register definitions in ESP-IDF v5.5.1](https://github.com/espressif/esp-idf/tree/v5.5.1/components/soc/esp32s3/register/soc)

[MIT license](LICENSE)
