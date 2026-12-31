#!/bin/bash
# read_logfs.sh — READ-ONLY copy of the Android LOGFS partition to the PC (rule: before/after first UFS-enabled boot).
# Usage: tools/pc/read_logfs.sh <tag>   (phone in Android, adb + KernelSU)
set -euo pipefail
cd "$(dirname "$0")/../.."
umask 077
S=$(python3 -I -B tools/pc/adb_device.py)
D=collect/$(date -u +%Y-%m-%d)-logfs-$1; mkdir -p -m 700 "$D"
P=$(adb -s "$S" shell -T "su -c 'readlink -f /dev/block/by-name/logfs'" | tr -d '\r')
echo "part=$P t=$(date -u +%FT%TZ)" > "$D/info.txt"
adb -s "$S" shell -T "su -c 'blockdev --getsize64 $P; ls -la /dev/block/by-name/ | grep -i -E \"logfs|modem|firmware|persist\"'" | tr -d '\r' >> "$D/info.txt"
adb -s "$S" exec-out "su -c 'dd if=$P bs=1M 2>/dev/null'" > "$D/logfs.img"
sha256sum "$D/logfs.img" >> "$D/info.txt"
file "$D/logfs.img" >> "$D/info.txt"
if command -v mdir >/dev/null || [ -x /tmp/opencode/mtools-root/usr/bin/mdir ]; then
  M=$(command -v mdir || echo /tmp/opencode/mtools-root/usr/bin/mdir)
  MTOOLS_SKIP_CHECK=1 "$M" -i "$D/logfs.img" -/ -a ::/ >> "$D/info.txt" 2>&1 || true
fi
cat "$D/info.txt"
