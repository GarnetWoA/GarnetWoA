#!/usr/bin/env bash
# Collect selected driver groups in one folder for a USB stick.
#   tools/pc/make_driver_folder.sh OUT_DIR [touch buttons battery bluetooth wifi gpu]
# For radios, use Android with USB debugging on; root is not needed. It is only read: the Wi-Fi and
# Bluetooth addresses and the name of its Wi-Fi board file, which comes from Xiaomi's official ROM.
# This data stays in ~/garnet-phone-data (or $GARNET_DATA) and is reused next time.
# OUT_DIR holds your addresses and Qualcomm files: do not share it.
set -euo pipefail
umask 077
die() { echo "ERROR: $*" >&2; exit 1; }
[ $# -ge 1 ] || { sed -n '2,7s/^# \{0,1\}//p' "$0"; exit 1; }
repo=$(cd "$(dirname "$0")/../.." && pwd)
[[ -n $1 && ! -L $1 ]] || die 'use a new output directory'
out=$(realpath -m -- "$1")
shift
if (($# == 0)); then set -- touch buttons battery bluetooth wifi; fi
packages=()
wifi=false; bt=false; gpu=false; compile=false
for group in "$@"; do
  case $group in
    touch) packages+=(qcgpio7280 qcgpi7280 minipep qcspi8380 ft3683touch); compile=true;;
    buttons) packages+=(qcspmi8380 qcpmic qcpmicgpio7280);;
    battery) packages+=(qcipcc qcrpen qcglink7280 qcpmicglink8280 qcbattminiclass8280);;
    bluetooth) packages+=(qcuart7180 qcbtaddvscregistry7180 qcbt7180); bt=true;;
    wifi) packages+=(qcipcrouter7280 qcsubsys7280 qcpdsr amssstats qcwlan7180); wifi=true; compile=true;;
    gpu) gpu=true; compile=true;;
    *) die "unknown group: $group";;
  esac
done
if $wifi && [[ " $* " != *' battery '* ]]; then die 'wifi needs battery'; fi
if $bt && [[ " $* " != *' touch '* ]]; then die 'bluetooth needs touch'; fi
data=${GARNET_DATA:-$HOME/garnet-phone-data}
case $repo in *[[:space:]]*) die "move the project to a folder without spaces: $repo" ;; esac
[ ! -e "$out" ] || die "$out exists; delete it or choose another folder"
python3 -I -c 'import sys; sys.exit(sys.version_info < (3, 11))' || die "Python 3.11 or later is needed"
for t in cabextract curl; do command -v $t >/dev/null || die "missing program: $t"; done

# Checked 2026-12-22: the same files as in OS3.0.304.0 on a global phone.
rom=https://bkt-sgp-miui-ota-update-alisgp.oss-ap-southeast-1.aliyuncs.com/OS3.0.2.0.WNRMIXM/garnet_global_images_OS3.0.2.0.WNRMIXM_20251222.0000.00_16.0_global_fa53491ef8.tgz
boards='2115c7cc768333ef14a5c9c2ba044cc78baebc3cf216d350bd2375fc550b9f09 bd_n16.bin
f7042e30b30b83bba09e8a0be004ec45f99bd3e0998a6e2ec7b612c8a6bc8081 bd_n16g.bin
8a57b5c0008d28b8e67f778574553d851cdb6c0caf65daf551e0ab4773808552 bd_n16i.bin
9b0229d0807163d4c51dd8089cfeed8e3e5f44a988985635d02658f743ebe5aa bd_n16j.bin
b555cfeb2c12a95cb56756227f878b20e7a3c55bf3d8ab4cc2cf5d645df457d4 bd_n16u.bin
20615554e4d91da8074d80a2053c18e5b7c9312c586778f2b396a118b7b3a242 bd_n16ug.bin
7487b67aac99ab16d209ec5d82d86435329454db9ae55c9adb23e4a3abb796ec bd_n16ui.bin
8e501ffc8f85ac0c12e630567c889c1abc86077f4118e6e81febe226a9fe8d47 bd_n16uj.bin'

board=$data/bd_n16g.bin
read_wifi=false
if $wifi && [[ ! -s $board || ! -s $data/wifi_mac.txt ]]; then read_wifi=true; fi
if $read_wifi || { $bt && [[ ! -s $data/bt_mac.txt ]]; }; then
  mkdir -p "$data"
  command -v adb >/dev/null || die "missing program: adb"
  serial=${GARNET_ADB_SERIAL:-$(adb devices | awk '$2 == "device" { print $1 }')}
  [ -n "$serial" ] && [ "$(wc -w <<<"$serial")" = 1 ] ||
    die "connect only your phone, in Android with USB debugging allowed (see: adb devices)"
  model=$(adb -s "$serial" shell getprop ro.product.device </dev/null | tr -d '\r')
  [ "$model" = garnet ] || die "this phone is '$model', not garnet"
  shell() { adb -s "$serial" shell -T "$1" </dev/null | tr -d '\r'; }
  save_mac() { # factory unicast addresses only: when Android hides one it shows a local (02:...) one
    [[ $2 =~ ^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$ && -n ${2//[0:]/} ]] && (( (0x${2:0:2} & 3) == 0 )) ||
      die "cannot read the $1 address; turn Wi-Fi and Bluetooth on in Android and run this again"
    echo "${2^^}" > "$data/$3"
  }
  if $bt && [[ ! -s $data/bt_mac.txt ]]; then save_mac Bluetooth "$(shell 'settings get secure bluetooth_address')" bt_mac.txt; fi
fi
if $read_wifi; then
  command -v 7z >/dev/null || die "missing program: 7z"
  save_mac Wi-Fi "$(shell 'dumpsys wifi' | sed -n 's/^.*wifi_sta_factory_mac_address=//p' | head -1)" wifi_mac.txt
  # Each regional model has its own board file: take the one Android loaded in this start. The kit
  # expects it under the name bd_n16g.bin.
  name=$(shell 'logcat -d -b all' | grep -aoE 'adrastea/bd_[a-z0-9]+\.bin' | tail -1) ||
    die "Android's log no longer shows the Wi-Fi file; restart the phone, wait a minute and run this again"
  echo "Wi-Fi board file: $name"
  file=${name##*/}
  sum=$(grep " $file\$" <<<"$boards" | cut -d' ' -f1) || die "unknown Wi-Fi board file $file"
  tmp=$(mktemp -d "$data/rom.XXXXXX"); trap 'rm -rf "$tmp"' EXIT
  echo "Downloading it from the official ROM (only the first part, a few hundred MB)..."
  # tar stops at the first match, so curl ends with a write error; 7z complains about the unused end of
  # the partition. The checksum decides.
  curl -sS "$rom" 2>"$tmp/curl.log" |
    tar -xz -C "$tmp" --occurrence=1 --wildcards --strip-components=2 '*/images/NON-HLOS.bin' 2>"$tmp/tar.log" || true
  7z e -y -o"$tmp" "$tmp/NON-HLOS.bin" "image/$name" >"$tmp/7z.log" 2>&1 || true
  echo "$sum  $tmp/$file" | sha256sum --quiet -c - ||
    { cat "$tmp"/*.log >&2; die "could not get $file from $rom"; }
  mv "$tmp/$file" "$board"
fi

if $wifi; then
  grep -q "^$(sha256sum < "$board" | cut -d' ' -f1) " <<<"$boards" || die 'unknown cached board file'
  GARNET_WLAN_MAC=$(<"$data/wifi_mac.txt")
  [[ -n $GARNET_WLAN_MAC ]] || die 'missing Wi-Fi address'
  export GARNET_WLAN_MAC
fi
if $bt; then
  GARNET_BT_MAC=$(<"$data/bt_mac.txt")
  [[ -n $GARNET_BT_MAC ]] || die 'missing Bluetooth address'
  export GARNET_BT_MAC
fi
if $compile; then bash "$repo/tools/kmdf_toolchain/setup.sh"; fi
mkdir -p "$(dirname "$out")"
part=$(mktemp -d "$out.part.XXXXXXXX")
log=$(mktemp "$out.log.XXXXXXXX")
echo "Build log: $log"
printf '%s\n' "$@" > "$part/groups.txt"
for package in "${packages[@]}"; do
  echo "Building $package"
  python3 -I "$repo/tools/qc-drivers/build.py" --package "$package" --firmware-dir "$data" --out-dir "$part/kit" >> "$log" 2>&1 ||
    { tail -20 "$log" >&2; die "driver build failed; full log: $log"; }
done
if $gpu; then
  mkdir -p "$part/kit"
  echo "Building garnetwddm (GPU; downloads about 0.5 GB, needs 4 GB free, 6 minutes on a 12-thread PC)"
  bash "$repo/tools/gpu/build.sh" "$part/kit/garnetwddm" >> "$log" 2>&1 ||
    { tail -20 "$log" >&2; die "GPU driver build failed; full log: $log"; }
fi
for f in DRIVERS.cmd drivers_step.ps1 install-drivers.ps1 Install-GarnetAmssStats.ps1 Install-GarnetWlanMac.ps1 \
         REMOVE_DRIVERS.cmd remove_drivers.ps1 GARNET.cmd first_run.ps1 garnet_settings.ps1; do
  cp "$repo/tools/win/$f" "$part/"
done
mv -Tn "$part" "$out"
[[ ! -e $part ]] || die "destination exists: $out"
echo "OK: $(ls "$out/kit" | wc -l) driver packages. Copy this folder to the USB stick: $out"
