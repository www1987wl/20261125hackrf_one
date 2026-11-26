# HackRF One bench bring-up

This project prepares a local HackRF One toolchain, programs a pinned stock firmware release, and runs a receive-only RF smoke test.

## Rebuild on Ubuntu

Target platform is Ubuntu 26.04 amd64. The host needs Bash, APT package indexes, curl, Python 3 and user access to the HackRF USB device. The verified host provided libc6 2.43, libusb 1.0.29 and single-precision FFTW 3.3.10. The project extracts the Ubuntu `hackrf` and `libhackrf0` packages at `2026.01.3-1`, and `dfu-util` at `0.11-3build1`, under `.hackrf/`. Setup also downloads and verifies the official v2026.01.3 firmware archive. The commands run as a normal user.

```bash
./setup.sh
./hackrf-local hackrf_info
```

The setup script can be rerun to rebuild the local tool directory. The firmware comes from the upstream release. See the [upstream firmware build instructions](https://github.com/greatscottgadgets/hackrf/blob/v2026.01.3/firmware/README) for custom firmware builds.

## Flash and measure

With exactly one HackRF One connected, run:

```bash
./flash.sh
./measure.py
```

`flash.sh` saves two matching reads of the original SPI flash under `.hackrf/flash.*` before writing. It checks the official image checksum, uses HackRF's board compatibility check, compares the programmed bytes with the firmware image, then resets the device and checks the booted version. Preserve the first backup if you need to retain the factory image. If the board does not re-enumerate after the software reset, press RESET or reconnect USB and run `./hackrf-local hackrf_info`.

`measure.py` defaults to a bounded 2.4 GHz receive sweep. It prints the strongest transient relative to that frequency bin's median. The output is a relative indication of RF activity for bring-up. Signal levels vary with the local RF environment. RF amplifier and antenna port power are disabled in the measurement script. To repeat the scan with a shifted tuning grid, or use the FM band:

```bash
./measure.py --range 2398 2498
./measure.py --range 88 108 --sweeps 10
```

## Verification

Validated on a connected HackRF One reporting revision r9, third-party manufacture, on 2026-11-26 (UTC+08:00).

| Check | Result |
| --- | --- |
| Setup and USB access | HackRF tools 2026.01.3, libhackrf 0.9.2, and dfu-util 0.11 launched from the project environment. |
| Original flash and programming | The original flash matched a second full read. The compatibility check passed and the programmed bytes matched the official image. |
| Boot after reset | The installed version changed from 2023.01.1 to 2026.01.3, USB API 1.10. |
| With firmware running | Completed a finite signed 8-bit I/Q capture with the expected length and varying samples. A sweep and a shifted sweep both detected transient energy in the same part of the 2.4 GHz band. |
| Tool input validation | Rejected an inverted measurement range. |

For service recovery, the setup includes the matching DFU image at `.hackrf/current/firmware-bin/hackrf_one_usb.dfu`. Follow the [official DFU recovery procedure](https://hackrf.readthedocs.io/en/stable/updating_firmware.html) if the board cannot boot, adapting `dfu-util` to `./hackrf-local dfu-util`. Recovery mode was not exercised during the normal boot acceptance test. Original firmware backups and local RF captures live under the ignored `.hackrf/` directory.

## 中文速查

在 Ubuntu 26.04 amd64 上运行 `./setup.sh` 安装项目内工具，`./hackrf-local hackrf_info` 检查设备，`./flash.sh` 备份并烧录，`./measure.py` 执行接收扫频。已在 HackRF One r9 实机通过闪存回读、复位启动、I/Q 采样和扫频。相对功率读数用于判断接收通路及环境 RF 活动。备份与采样文件保留在本机 `.hackrf/`。
