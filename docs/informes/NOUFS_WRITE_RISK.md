# UFS access and Android recovery

Device permissions: [Safety](../../AGENTS.md#safety). The installation guide
uses RAM boot and an external SSD. RAM boot alone says nothing about writes
made by firmware while it runs.

## Current firmware

- **OBSERVED:** G107, G108, G109, G112 and G112r include `UFSDxe`; G48
  predates this configuration. The G107 recipe keeps `SdccDxe` and `UFSDxe`
  in the platform driver lists. [ADSP loading](ADSP_LOAD_PLAN.md#2-working-route-one-action-in-platformbootmanagerafterconsole)
  uses the internal `modem_a` volume. Preserve that working path.
- **OBSERVED:** NV variables are emulated and Qualcomm `VariableDxe` is
  absent. `EnableLogFsSyncInRetail=0x1` comes from the compiled garnet
  `ConfigurationMapLib.c`, not the unused setting in `uefiplat.cfg`.
  The earlier LOGFS comparison covered G56, which saw no UFS partitions.
  **UNKNOWN:** actual LOGFS, secure storage or RPMB writes on later boots.
- **OBSERVED:** `PartitionDxe/Gpt.c` can restore an invalid GPT copy from a
  valid one via `GptLib/Gpt.c`. Two valid copies skip this repair.
  **UNKNOWN:** whether it has ever run on the phone's internal storage.
- **OBSERVED:** the menu patch allows hidden options. `Mass Storage` can
  pass LU0 to USB block I/O; `FFU Mode` starts a firmware update application.
  Neither is needed to boot the SSD. The user reported no visible Android
  impact. Host write access and FFU behavior on this phone remain unverified.

## Before a Windows UFS driver

G107 exposes no UFS controller in its DSDT. Windows disk policy alone cannot
enforce write protection. Review controller handoff, automatic driver binding,
GPT repair, logging and secure storage before exposing the device. Start with
isolated read-only tests; check that writes, trim and automatic initialization
are blocked. Identify each proposed writable range and its Android dependencies.
Record a recovery path independent of Windows, compare protected data against
a baseline that accounts for normal Android boots, and verify that Android
starts and user data remains accessible. Follow Safety for each new experiment.

## Historical NOUFS analysis (G5)

Scope: could enabling `UFSDxe`/`SdccDxe` allow internal writes during USB boot?
The former `Mu-garnet.img` SHA-256 `f1abbdbb38e5…` was the G5-era image and is now deleted
(recipe G5, `the G5 recipe history`); it is not the current image hash.
The analysis below assumes the historical zero-write requirement.

### Historical recipe
`git diff` shows only deletion of `SdccDxe.inf`/`UFSDxe.inf` from `APRIORI.inc`/`DXE.inc`.
`PcdEmuVariableNvModeEnable=TRUE` → only `VariableRuntimeDxe` dispatched (RAM-backed NV vars, FTW
not registered); Qualcomm `VariableDxe.efi` is **not** included. `MsBootPolicy.c` still calls
`SetVariable` to delete unused Boot#### — RAM write only, not UFS.

### Log flush without UFS BlockIo
`EnvDxe.efi` (dispatched first) implements an EBS log flush to `LOGFS:\`
(internal UFS, per cfg comment + `SecParti.cfg` GPT
layout). With NOUFS there is no UFS BlockIo ⇒ no LOGFS FAT volume ⇒ flush cannot reach UFS.
Observed `App Log Flush: 0 ms` on early boots was consistent with a no-op/failed flush.
`ULogDxe.efi` (also dispatched) has the same `LOGFS:\`/file-write code path.

### UFS driver examined
`UFSDxe.inf` points to `UFSDxe.patched.efi` (sha256 `2d80f0c6…`, vs stock `d327c904…`): exactly 8
bytes differ at one UFS config-request branch (parameter `0xd0`); it does **not** touch
`WriteBlocks`/UNMAP/purge/RPMB/GPT or the EBS `ufs_set_device_mode` callback
(`gEfiEventExitBootServicesGuid`, registered at `0x3c54`). `SdccDxe.efi` adds no UFS write by
itself (SD/MMC only); **`UFSDxe` is the determining driver.**

### Historical verdict under the zero-write requirement
An enabled, reachable write path to `LOGFS:\` on UFS exists; only the absent UFS BlockIo provider
prevents it. Re-adding `UFSDxe.inf` supplies that provider and re-enables UFS WRITE/UNMAP/purge/
RPMB/GPT and the EBS device-mode callback.

The 8-byte patch provides no write protection. This static analysis did
not capture a runtime UFS `WriteBlocks` trace.
