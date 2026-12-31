#!/bin/bash
# Neither launcher may start work without an explicit FREE.
set -euo pipefail
cd "$(dirname "$0")"
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
mkdir -p "$t/app/tools/pc" "$t/bin" "$t/trial"
sed "s|/tmp/opencode/|$t/|g" pc/phone-guard.sh > "$t/app/tools/pc/phone-guard.sh"
for f in phone-trial devtool; do
    sed "s|/tmp/opencode/|$t/|g" "pc/$f.sh" > "$t/app/tools/pc/$f.sh"
done
export PATH="$t/bin:$PATH" MARK="$t/started"
printf '#!/bin/bash\ntouch "$MARK"\nexit 9\n' > "$t/bin/ssh"
chmod +x "$t/bin/ssh"
echo 'touch "$MARK"' > "$t/trial/run.sh"
cd "$t/app"
phone=../Adreno710-KMD/drivers/garnet-wddm/phone
mkdir -p "$phone"
for state in missing BUSY FREE; do
    if [[ $state != missing ]]; then echo "echo $state" > "$phone/phone-status.sh"; fi
    for tool in devtool phone-trial; do
        rm -f "$MARK"
        args=("$t/trial")
        if [[ $tool == devtool ]]; then args=("$t/$state" frames example.exe); fi
        rc=0
        bash "tools/pc/$tool.sh" "${args[@]}" || rc=$?
        if [[ $state == FREE ]]; then
            [[ -f $MARK ]]
        else
            [[ $rc == 4 && ! -e $MARK ]]
        fi
    done
done
rm -f "$MARK"
rc=0
flock "$t/garnet-trial.lock" bash tools/pc/phone-trial.sh "$t/trial" || rc=$?
[[ $rc == 4 && ! -e $MARK ]]
echo 'Phone guard PASS'
