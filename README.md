# Whisplay U-Boot

Custom Raspberry Pi U-Boot build with boot logos for the [Whisplay HAT](https://github.com/PiSugar/Whisplay) SPI LCD and the [Whisplay Hat+](https://github.com/PiSugar/whisplay-plus) MIPI DSI LCD.

## Supported Hardware

- Raspberry Pi Zero 2W (BCM2837)
- Raspberry Pi 3 Model B/B+ (BCM2837)
- Raspberry Pi 4 Model B (BCM2711)
- Raspberry Pi CM4 (BCM2711)
- Raspberry Pi 5 (BCM2712)
- Raspberry Pi CM5 (BCM2712)

## What It Does

1. Pi firmware loads U-Boot instead of the kernel directly
2. On Whisplay HAT, U-Boot displays `logo_lcd_240_280_rgb565.bmp` on the ST7789 SPI LCD (240×280) before starting Linux.
3. On Whisplay Hat+, U-Boot detects the enabled ST7701P panel in the firmware device tree and skips SPI logo and GPIO initialization. It boots Raspberry Pi OS with `initramfs8` (Pi 3/4) or `initramfs_2712` (Pi 5/CM5). The Linux DSI drivers and Plymouth display the logo during initramfs, before the desktop starts.

The BMP is optional for the SPI LCD. The Whisplay Hat+ splash uses its own PNG bundled into the initramfs.

## Building

### Prerequisites

```bash
sudo apt-get install gcc-aarch64-linux-gnu make git bison flex libssl-dev
```

### Build (generic, supports all Pi models)

```bash
git clone https://github.com/PiSugar/whisplay-u-boot.git
cd whisplay-u-boot
bash build.sh
```

The output binary is at `output/u-boot-whisplay-rpi-arm64.bin`. The boot logo
BMP is already stored at `img/logo_lcd_240_280_rgb565.bmp`.

### Native compile on aarch64 Pi

```bash
CROSS_COMPILE="" bash build.sh
```

## Deployment

### Install from a Raspberry Pi

On a 64-bit Raspberry Pi OS system:

```bash
curl -fsSL https://raw.githubusercontent.com/PiSugar/whisplay-u-boot/main/install.sh | bash
```

Install a specific release:

```bash
curl -fsSL https://raw.githubusercontent.com/PiSugar/whisplay-u-boot/main/install.sh | VERSION=v0.1.0 bash
```

The installer only runs on 64-bit Raspberry Pi Linux. It downloads
`u-boot-whisplay-rpi-arm64.bin` and `logo_lcd_240_280_rgb565.bmp` from the
selected GitHub release assets, backs up `/boot/firmware/config.txt`, installs
the files, and sets `enable_uart=1`, `uart_2ndstage=1`, and
`kernel=u-boot-whisplay-rpi-arm64.bin`.

### Manual Install

1. Copy the binary and logo BMP to the boot partition:

```bash
sudo cp output/u-boot-whisplay-rpi-arm64.bin /boot/firmware/
sudo cp img/logo_lcd_240_280_rgb565.bmp /boot/firmware/
```

2. Edit `/boot/firmware/config.txt`, add:

```ini
enable_uart=1
uart_2ndstage=1
kernel=u-boot-whisplay-rpi-arm64.bin
```

3. Reboot to see the SPI logo. For Whisplay Hat+, install the DSI splash below.

### Whisplay Hat+ DSI Splash

On 64-bit Raspberry Pi OS, install the Whisplay Hat+ display driver and its
device tree overlay before setting up the splash. Install a U-Boot binary built
from this checkout using the manual steps above. The BMP copy is optional for
Whisplay Hat+.

```bash
sudo apt-get install plymouth plymouth-themes initramfs-tools
sudo bash plus-splash/install.sh
sudo reboot
```

The installer selects the Whisplay Plus Plymouth theme and rebuilds the running
kernel's initramfs with the ST7701P panel module and the available Raspberry Pi
DSI drivers. It adds `quiet splash plymouth.ignore-serial-consoles` to
`cmdline.txt`. The 200-pixel-wide white Whisplay logo is centered on the black
480×640 screen. Plymouth can also draw the theme on connected HDMI displays.

## Boot Logo

The source logo is `img/logo.png`. The generated U-Boot display asset is
checked in as `img/logo_lcd_240_280_rgb565.bmp`.

- Output format: 16-bit RGB565 BMP (Windows 3.x format, BI_BITFIELDS compression)
- Resolution: 240×280 pixels
- File name: `logo_lcd_240_280_rgb565.bmp`
- Location on Pi: root of the boot FAT partition (`/boot/firmware/`)

## How It Works

- Based on Xen Troops' **rpi5-2024.04-xt** branch of U-Boot
- Uses **direct SPI register access** (no U-Boot DM/DTS dependency) for maximum reliability
- Auto-detects SoC via ARM MIDR register:
  - Cortex-A53 (0xD03) → BCM2837 (peripheral base `0x3F000000`)
  - Cortex-A72 (0xD08) → BCM2711 (peripheral base `0xFE000000`)
  - Cortex-A76 (0xD0B) → BCM2712 (RP1 GPIO + DW_apb_ssi SPI)
- SPI clock:
  - BCM2837/BCM2711: core_clk / 4 (≈62.5 MHz on Pi 3/Zero2W, ≈125 MHz on Pi 4)
  - BCM2712: RP1 SPI0 at ≈20 MHz
- Custom BOOTCOMMAND handles both Pi 5 (`kernel_2712.img`) and Pi 3/4 (`kernel8.img`)
- `CONFIG_BOOTDELAY=-2` prevents hang on Pi 5 (UART RX floating issue)
- `kernel_comp_addr_r`/`kernel_comp_size` set for gzip-compressed kernel images
- Does **not** set `bootargs` — preserves firmware DTB cmdline (no hardcoded PARTUUID)
- GPIO pin mapping (BCM numbering):
  - DC: GPIO 27
  - RST: GPIO 4
  - BL: GPIO 22
  - SPI0: CE0=GPIO8, MOSI=GPIO10, SCLK=GPIO11

## File Structure

```
├── build.sh                  # Automated build script
├── cmd/
│   └── cmd_show_logo.c      # U-Boot show_logo command
├── configs/
│   └── whisplay_rpi_arm64_defconfig  # Unified Pi 3/Zero2W/4/CM4/5/CM5 build
├── img/
│   ├── logo.png             # Source boot logo
│   └── logo_lcd_240_280_rgb565.bmp  # Generated boot logo used by U-Boot
└── output/                   # Build output (generated)
    └── u-boot-whisplay-rpi-arm64.bin
```

## Reverting to Normal Boot

Remove or comment out the `kernel=` and `uart_2ndstage=` lines in `/boot/firmware/config.txt`:

```
# kernel=u-boot-whisplay-rpi-arm64.bin
# uart_2ndstage=1
```

## Known Issues

- **Pi 5/CM5 with Whisplay HAT**: Boot can take ~10s longer due to the `pci enum` timeout in PREBOOT.

## License

- `cmd_show_logo.c`: GPL-2.0+
- U-Boot: GPL-2.0+
