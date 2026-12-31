# Garnet agent entry

Integration checkout. Use `docs/INDEX.md` for the relevant component.
Edit sources in the owning checkout. Pin verified commits here.
Before restructuring docs read `docs/DOCS_PROCESS.md`.

## Safety

This section governs device work across GarnetWoA and GarnetLab. Android must remain bootable with user data intact. Harmless changes are acceptable. Historical approvals apply only to their recorded scope.

- **UFS:** preserve working firmware behavior. Safe reads are allowed. Before each new change or experiment that could write internal storage, identify the target, possible indirect writes, Android impact and recovery path. Obtain explicit user approval for that scope before proceeding. Stop if Android boot or data cannot be protected. Before exposing UFS to Windows, review GPT repair, LOGFS, RPMB and automatic writes in `docs/informes/NOUFS_WRITE_RISK.md`.
- **Boot:** use `fastboot boot` from RAM. Minimize Mu-Silicium changes. Avoid `fastboot flash`; any flash or bootloader change requires a specific justification, a recovery plan and explicit prior user approval. Keep the existing recovery, `PcdEmuVariableNvModeEnable=TRUE` and Qualcomm VariableDxe excluded. Never write via EDL, Firehose or QFIL (including `rawprogram` and erase operations).
- **Android:** announce necessary data collection and side effects. Read-only ADB and temporary diagnostic mounts/tracing need no separate confirmation when safe. Restore temporary state; disclosed diagnostic mounts may remain until reboot. Keep results private and avoid persistent changes or `adb push`. Use the selected device (`adb -s "$GARNET_ADB_SERIAL" shell -T "su -c sh"` with scripts on stdin). Check `ro.product.device`; ask before reading an unexpected model. Never read `/sys/bus/nvmem/devices/qfprom0/nvmem` (reboot risk).
- **Windows USB:** modify only from running Windows, for approved work (includes the driver work in **Workflow**); on the PC mount read-only. No offline DISM, restore points or Driver Verifier (boot hang). Hibernation and automatic sleep stay off; develop with the screen on. Never connect the SSD and the 23H2 fallback stick together; before using the stick read `docs/informes/WIN_CLEANUP.md`. Other Windows versions: separate disk, when the user asks.
- **Publishing:** never Qualcomm binaries, firmware or INF text (`docs/adr/0003-reproducible-driver-kit.md`); never the test-signing PFX, its password or the maintainer SSH key; never MACs, IPs, serials, home paths, personal email, the per-boot log or `.opencode/`.
- **Downloads:** own new `0700` directory; review origin and hash and approve each installer before running it; `python3 -I`.
- **Captures:** never reset, reboot or unplug while capturing or a dump is pending. Read-only, only with the audited `.deps/downloads/qdl/build/qdl`; before every capture read `docs/informes/INFORME_RECOLECCION_LOGS.md` (SHA256 check, directory, command). Dumps never upload.
- No second ARM64 device; QEMU user-mode only for offline harness checks.

## Workflow

- **Record once.** Briefly record change, hash, boot, result, cause or UNKNOWN and evidence. WDDM: use `patches/result.py` in the sibling Adreno710-KMD checkout; the `patches/` and `collect/` paths below resolve there. Maintainer: dumps live in `../../GarnetLab/dumps/`; `tools/local.env` links to `../../GarnetLab/config/local.env` from the integration root. Guides require reproducible success.
- New private evidence: `collect/<component>/<topic>/<date>-<experiment>/` (0700; omit topic if redundant); old prefixes: `collect/paths.tsv`. Keep original captures and pinned build/dependency trees in place. PC tools in `tools/pc/`, private maintenance in `patches/`. Never write to the sibling GarnetLinux tree.
- WDDM builds: `drivers/garnet-wddm/new.sh` in Adreno710-KMD, never from the old private workspace; DriverVer `0.0.<build>.0` rises per build; fresh package and evidence path. Build success alone never qualifies as stable.
- Label OBSERVED / INFERRED / UNKNOWN; never mix boots; loaded driver ≠ function.

## Phone tests

- Discriminating read-only probe before a blind fix; reading protected or unclocked MMIO from Windows is a WHEA crash.
- **Every failure must be traceable to its change.** Default: one variable per image or driver change, each result analyzed before the next. Group only to save boots, each change with its own evidence and sign of failure; log the group; unclear failure → split it. Three boots without progress → static analysis.
- Asking for a boot: exact `fastboot boot` command in a bash block; say as soon as the phone is no longer needed. The user reports failures: do not ask to confirm the boot.
- **Every phone test answers one question the PC cannot.** First define PASS and FAIL signs and tell the user the question, the duration and whether they may touch the phone. Announce and start it yourself, do not ask first (user, 2026-12-25). Shortest run that can answer; stop when it does. Intermittent failure: about 10 times what it took to fail; if unknown, pick a time and say what it leaves unproven. Every new build: minimum checks that nothing broke; full stability run always before calling a build stable (user, 2026-12-24).
- **Do not chase a root cause unless it blocks** the next step, makes the phone unusable, or risks data or a safety rule. Otherwise write evidence, workaround and cause UNKNOWN, and go on (user, 2026-12-24).
- Use targeted tests and affected regressions by default to save phone time. Run a full suite only for a required stability gate or a specific risk narrower tests cannot cover; explain why first (user, 2026-12-27). WDDM: `patches/phone_tests.py plan` picks the tests; `go.sh` refuses a full run without a reason and a risky miniport change (GPU registers, power, reset, job queue, GPU memory) without an independent review.
- User scripts live in `tools/win/`; only short one-liners inline. Syntax-check PowerShell with the host `pwsh` parser before transfer; multiline scripts via `scp` and `-File`, never stdin.
- Test-signed driver work over SSH is authorized, including `bcdedit`, registry, services and net/BT/USB drivers. Leave planned Windows restarts to the user. Preserve emergency recovery; announce any armed restart. Capture only for a specific question. Ask before deleting or trimming images, dumps, captures, recovery packages or unknown material.
- New Stable promotions require a full pass and a successful cold boot of the same package, with evidence for both. A Windows restart followed by `fastboot boot` counts as a cold boot; no power off needed (user, 2026-12-31). Historical exceptions create no precedent.

## Build and remote link

- UEFI/ACPI image work: use the `garnet-boot-image` skill of UEFI-Garnet; contributors: `uefi/README.md`.
- Commit each verified change locally after checking the staged diff and privacy. Push only with explicit approval, including after UEFI export.
- Drivers: load the local skill `garnet-driver-deploy` before building, testing or installing one; toolchain `docs/informes/KMDF_TOOLCHAIN.md`. Installation and rollback scripts: `tools/win/`; test-signing ON.
- `ssh garnet` = 25H2 over Wi-Fi. Device values: `tools/local.env` (safe to source in bash; contributors copy `tools/local.env.example`; Python via `tools/pc/localenv.py`); Windows scripts take values as parameters.
