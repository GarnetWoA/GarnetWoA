#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
check() {
  local plan
  plan=$(./build.sh --plan "$2")
  [[ $plan == "$1" ]] || { echo "unexpected plan: $plan"; exit 1; }
}
check 'touch buttons battery bluetooth wifi' --all
check 'buttons' buttons
check 'touch bluetooth' bluetooth
check 'battery wifi' wifi
check 'touch battery wifi uefi' 'wifi,touch,wifi,uefi'
check 'uefi' uefi
check 'gpu uefi' 'gpu,uefi'
check 'buttons gpu' '7 2'
if ./build.sh --plan 'buttons,invalid'; then exit 1; fi
[[ $(echo '2 6' | ./build.sh --plan | tail -1) == 'buttons uefi' ]]
