# Sourced from the integration root. Keep the lock through the trial.
exec 9>/tmp/opencode/garnet-trial.lock
flock -n 9 || { echo 'phone busy'; exit 4; }
st=../Adreno710-KMD/drivers/garnet-wddm/phone/phone-status.sh
[[ -f $st ]] || { echo "missing $st" >&2; exit 4; }
bash "$st" | grep '^FREE' || { echo 'phone busy'; exit 4; }
