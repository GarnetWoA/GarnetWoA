"""Select one Android device before privileged reads."""
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from localenv import get


def pick_serial(explicit=None):
    excluded = get("GARNET_ADB_EXCLUDE")
    serial = (explicit or get("GARNET_ADB_SERIAL"))
    if not serial:
        rows = subprocess.check_output(["adb", "devices"], text=True).splitlines()
        devices = [p[0] for p in map(str.split, rows) if p[1:2] == ["device"] and p[0] != excluded]
        if len(devices) != 1:
            raise SystemExit("Select one phone with GARNET_ADB_SERIAL")
        serial = devices[0]
    if serial == excluded:
        raise SystemExit("Excluded ADB device")
    try:
        model = subprocess.check_output(
            ["adb", "-s", serial, "shell", "getprop", "ro.product.device"],
            text=True, stderr=subprocess.DEVNULL,
        ).strip()
    except (OSError, subprocess.CalledProcessError):
        raise SystemExit("Cannot read the Android device model") from None
    if model != "garnet":
        print("Unexpected Android device. Continue reading? [y/N]", file=sys.stderr)
        if not sys.stdin.isatty() or sys.stdin.readline().strip().lower() != "y":
            raise SystemExit("Cancelled")
    return serial


if __name__ == "__main__":
    if sys.stdout.isatty():
        raise SystemExit("Internal helper for read_logfs.sh")
    print(pick_serial())
