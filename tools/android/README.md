# collect_android.sh -- read-only hardware facts for Windows ACPI (garnet / SM7435).
Run on the PC; requires root on the device (Magisk su).
Usage: `SERIAL=<adb-serial> tools/android/collect_android.sh`
Refuses if SERIAL unset or getprop ro.product.device != garnet.
Never writes to the device: no sys/proc writes, mounts, reboots, setprop or dd.
debugfs is read only if already mounted; otherwise a note is printed and skipped.
Creates a private 0700 dir `collect/collect_android_<UTC timestamp>/`.
Outputs: getprop, uname, cmdline, cpuinfo, interrupts, iomem, dmesg_full, dmesg_filtered.
dt_base.tar, debug_* (regmap/pinctrl/gpio/clk/regulator/interconnect/spmi), cpufreq, cpuidle.
thermal, power_supply, input, spmi, platform, modules, firmware list, remoteproc, MANIFEST.

Announce collection first and follow [Safety](../../AGENTS.md#safety).
Run `collect_android_full.sh` on the PC. For the other scripts below use
`adb -s "$GARNET_ADB_SERIAL" shell -T "su -c sh" < script`.
- `collect_android_full.sh` — read-only full hardware/firmware collection (complements the above).
- `wifi_wpss_readonly.sh` — read-only Wi-Fi/WPSS facts.
- `gpu_gmu_readonly.sh` — read-only GPU/GMU/RPMh facts.
- `gpu_gmu_trace.sh` — volatile GPU/GMU ftrace: mounts debugfs/tracefs if absent and toggles the screen. It leaves mounts until reboot. Account for these effects before collecting.
