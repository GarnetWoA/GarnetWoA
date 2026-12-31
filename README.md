# Garnet Windows on ARM

Experimental Windows 11 ARM64 (25H2) port for the Xiaomi Redmi Note 13 Pro 5G
(`garnet`, SM7435). Windows runs from an external USB drive. Mu-Silicium UEFI is
loaded into RAM with `fastboot boot` and is never flashed.

The [installation guide](docs/INSTALL.md) covers touch, buttons, battery,
Bluetooth and Wi-Fi. Windows uses its basic display driver with this setup.
The [GPU source repositories](#graphics) are public. The accelerated driver
tested on the phone requires additional inputs and has no installable release.

## Quick start

**[Start here: run Windows from a USB SSD](docs/INSTALL.md)**

Read the risks and driver limits before erasing a disk. Clone the integration
repository with its five pinned submodules:

```bash
git clone --recurse-submodules https://github.com/GarnetWoA/GarnetWoA.git "$HOME/garnet-woa"
cd "$HOME/garnet-woa"
```

For an existing clone, run `git submodule update --init --recursive`.

Run `./build.sh` on Linux. Press Enter for all 21 driver packages, or enter
`A 6` for the drivers and the optional RAM boot image. Use `./build.sh --plan`
to preview the selection. The GPU driver is still in development.
Keep the output private. Windows on the phone signs the drivers at install time.

## Risk and disclaimer

This is experimental, unsupported work with no warranty. The project is designed
to leave Android intact: do not flash firmware or write Android partitions, GPT,
RPMB or persistent UEFI variables. Firmware can automatically repair an invalid
GPT copy; see the [UFS risk analysis](docs/informes/NOUFS_WRITE_RISK.md).
An unlocked bootloader is required; unlocking may erase data. Back up your device
and understand the risks before proceeding. Windows test-signing is enabled for
the project's test-signed drivers, reducing system security.

## Status

Updated 2026-12-31. Tested on one phone with Windows 11 25H2.

- ✅ works by following the guide
- 🧪 tested with the experimental GPU driver; unavailable in the standard installation
- 🚧 not finished
- ❌ does not work, not planned

| Feature | | Details |
|---|---|---|
| Desktop, restart, shutdown | ✅ | Every start needs a PC (`fastboot boot`) |
| Sleep | ✅ | Modern Standby enters and resumes; no deep CPU idle. With the GPU driver only the screen goes off (tested up to 27 minutes); battery use then is not measured |
| CPU | ✅ | 8 cores at fixed clocks, big cores at 1.9 GHz (Android reaches 2.4 GHz); no frequency scaling |
| RAM | ✅ | Windows sees 6953 MB; about 1 GB stays reserved |
| Touch | ✅ | 10 points; no tap to wake |
| Power and volume buttons | ✅ | |
| Battery and charging | ✅ | |
| Bluetooth | ✅ | Audio and PAN included |
| Wi-Fi | ✅ | 2.4 and 5 GHz |
| USB | ✅ | USB 2.0: storage, input, hubs, passive USB-C to USB adapter |
| GPU: desktop, Direct3D 11, Vulkan | 🧪 | Own WDDM driver for the Adreno 710, loaded by Windows at boot; Direct3D feature level 11_0; recovers when a GPU job hangs |
| Brightness | 🧪 | From Windows settings. Night light has no effect with the current driver |
| 60, 90 and 120 Hz | 🧪 | From Windows settings |
| Direct3D 12 | 🧪 | Installed with the driver, for ARM64 programs; feature level 11_0 |
| OpenGL | 🧪 | Version 4.6 for ARM64 programs; Khronos sample: 1,752 passed, 298 unsupported, 0 failed. Full conformance untested |
| Lower resolutions | 🧪 | 1080x2400 and 720x1600, from Windows settings |
| GPU power saving, higher clocks, x86/x64 programs | 🚧 | Power saving in development; the rest not started |
| Internal speakers | ❌ | Bluetooth audio works |
| Cameras, sensors, modem | ❌ | |
| Internal storage (UFS) | ❌ | Unavailable to Windows. UEFI uses it to load firmware. |
| Start without a PC | ❌ | Would need flashing |

Without the GPU driver, Windows uses its basic display driver: no acceleration,
fixed brightness and refresh rate. Hardware support is not guaranteed on another
installation, and the boot image alone does not include the drivers. Evidence
and limits: [current status](docs/STATUS.md).

## Components

The [driver kit guide](docs/DRIVER_KIT.md) explains what the installer
downloads, builds and signs. Use the pinned revisions for installation.

| Repository | Path in this checkout | Purpose |
|---|---|---|
| [UEFI-Garnet](https://github.com/GarnetWoA/UEFI-Garnet) | `uefi/` | G107 RAM boot recipe |
| [GarnetKit](https://github.com/GarnetWoA/GarnetKit) | `tools/kmdf_toolchain/` | ARM64 driver build tools for Linux |
| [GarnetDriverKit](https://github.com/GarnetWoA/GarnetDriverKit) | `tools/qc-drivers/` | Driver sources, checksums and packaging rules |
| [GarnetPower](https://github.com/GarnetWoA/GarnetPower) | `drivers/minipep/` | Power management plugin for the SPI stack |
| [FT3683Touch](https://github.com/GarnetWoA/FT3683Touch) | `drivers/ft3683touch/` | Touchscreen driver |

## Graphics

These are separate development repositories. The test phone used G112r and
WDDM 0.0.116.0. The public G107 recipe does not provide that configuration.
Proprietary firmware and device captures are excluded.

- [Adreno710-KMD](https://github.com/GarnetWoA/Adreno710-KMD) — WDDM kernel driver and display support.
- [Adreno710-Mesa](https://github.com/GarnetWoA/Adreno710-Mesa) — Mesa patches and Turnip build scripts.
- [Adreno710-D3D11](https://github.com/GarnetWoA/Adreno710-D3D11) — ARM64 Direct3D 11 driver.
- [Adreno710-D3D12](https://github.com/GarnetWoA/Adreno710-D3D12) — ARM64 Direct3D 12 driver.

## Documentation and agents

Start with the [documentation index](docs/INDEX.md),
[status](docs/STATUS.md), and [technical reference](docs/REPLICATION_GUIDE.md).
AI agents must read [AGENTS.md](AGENTS.md) for safety and workflow rules.
Contributors: activate the publication hook with `git config core.hooksPath .githooks`.

## Credits

- [Project-Silicium / Mu-Silicium](https://github.com/Project-Silicium/Mu-Silicium)
  for the UEFI foundation.
- [WOA-Project / Qualcomm-Reference-Drivers](https://github.com/WOA-Project/Qualcomm-Reference-Drivers)
  for upstream driver sources used in this work.
- [ximiyad123](https://github.com/ximiyad123) for the xHCI hub enumeration
  fixes (PR #1).
- [Mesa](https://www.mesa3d.org/) (Turnip, Zink), [DXVK](https://github.com/doitsujin/dxvk),
  [vkd3d-proton](https://github.com/HansKristian-Work/vkd3d-proton) through the
  [D-Ogi fork](https://github.com/D-Ogi/vkd3d-proton), and Triton (Turing Software),
  the foundations of the user-mode graphics drivers.
- [qdl](https://github.com/linux-msm/qdl) contributors for the diagnostic
  capture tool; this project uses an audited local build.

See [NOTICE.md](NOTICE.md) for pinned revisions, third-party terms and trademarks.
Project-authored material is licensed under the [MIT License](LICENSE), except
where third-party terms apply.
