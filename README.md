# Garnet Windows on ARM

Experimental Windows 11 ARM64 (25H2) port for the Xiaomi Redmi Note 13 Pro 5G
(`garnet`, SM7435). Windows runs from an external USB drive. Mu-Silicium UEFI is
loaded into RAM with `fastboot boot` and is never flashed.

The [installation guide](docs/INSTALL.md) covers touch, buttons, battery,
Bluetooth and Wi-Fi. Windows uses its basic display driver with this setup.
An experimental [GPU driver](docs/INSTALL.md#8-optional-gpu-driver) can be built and added;
that build has not been tested on a phone yet.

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
to preview the selection. Option `7` adds the experimental GPU driver.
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

Updated 2027-01-02. Tested on one phone with Windows 11 25H2.

- ✅ works by following the guide
- 🧪 tested with the experimental GPU driver; optional step of the guide, not in the standard installation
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
| Battery and charging | ✅ | The percentage can lag and jump at a restart; power draw is not shown |
| Bluetooth | ✅ | Audio and PAN included |
| Wi-Fi | ✅ | 2.4 and 5 GHz |
| USB | ✅ | USB 2.0: storage, input, hubs, passive USB-C to USB adapter |
| GPU: desktop, Direct3D 11, Vulkan | 🧪 | Own WDDM driver for the Adreno 710, loaded by Windows at boot; Direct3D feature level 11_0; recovers when a GPU job hangs |
| Brightness | 🧪 | From Windows settings. Night light has no effect with the current driver |
| 60, 90 and 120 Hz | 🧪 | From Windows settings |
| Direct3D 12 | 🧪 | Installed with the driver, for ARM64 programs; feature level 11_0 |
| OpenGL | 🧪 | Version 4.6 for ARM64 programs; Khronos sample: 1,752 passed, 298 unsupported, 0 failed. Full conformance untested |
| Lower resolutions | 🧪 | 1080x2400 and 720x1600, from Windows settings |
| GPU power saving, higher clocks, x86/x64 programs | 🚧 | The GPU runs at 295, 345 or 500 MHz by load (0.0.125.0). Switching off between jobs and x86/x64 programs: not finished |
| Hardware video decoding, HDR | 🚧 | Studied only; both need large work |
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
| [UEFI-Garnet](https://github.com/GarnetWoA/UEFI-Garnet) | `uefi/` | RAM boot image recipe |
| [GarnetKit](https://github.com/GarnetWoA/GarnetKit) | `tools/kmdf_toolchain/` | ARM64 driver build tools for Linux |
| [GarnetDriverKit](https://github.com/GarnetWoA/GarnetDriverKit) | `tools/qc-drivers/` | Driver sources, checksums and packaging rules |
| [GarnetPower](https://github.com/GarnetWoA/GarnetPower) | `drivers/minipep/` | Power management plugin for the SPI stack |
| [FT3683Touch](https://github.com/GarnetWoA/FT3683Touch) | `drivers/ft3683touch/` | Touchscreen driver |

## Graphics

`tools/gpu/` builds the driver from pinned commits of these repositories:
[optional GPU driver](docs/INSTALL.md#8-optional-gpu-driver). The build and its
installer have not been tested on a phone yet; the maintainer's package 0.0.116.0 has. The kit does not build the newer stable 0.0.125.0 yet; its source is in Adreno710-KMD.
Firmware is downloaded, never redistributed.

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
