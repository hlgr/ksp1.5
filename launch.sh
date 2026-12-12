#!/usr/bin/env bash
set -Eeuo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
game="$root/game"
[[ -f "$game/KSP_x64.exe" ]] || { echo "KSP 1.5 is not installed." >&2; exit 1; }
export WINEPREFIX="$root/prefix"
export GAMEID=umu-default
export STORE=gog
export PROTONPATH="$root/proton/GE-Proton11-17"
[[ -x "$PROTONPATH/proton" ]] || { echo "Pinned Proton build missing." >&2; exit 1; }
if command -v nvidia-smi >/dev/null && nvidia-smi -L >/dev/null 2>&1; then
  export __NV_PRIME_RENDER_OFFLOAD=1
  export __GLX_VENDOR_LIBRARY_NAME=nvidia
  export __VK_LAYER_NV_optimus=NVIDIA_only
fi
cd "$game"
mkdir -p "$WINEPREFIX" "$root/logs"
exec >>"$root/logs/launch.log" 2>&1
command=(umu-run "$game/KSP_x64.exe" -force-d3d11 "$@")
if ! command -v powerprofilesctl >/dev/null; then
  echo "powerprofilesctl unavailable; starting with the current profile."
  exec "${command[@]}"
fi

profiles=$(powerprofilesctl list) || profiles=
if ! grep -Eq '^[[:space:]*]*performance:' <<< "$profiles"; then
  echo "Performance profile unavailable; starting with the current profile."
  exec "${command[@]}"
fi

help=$(powerprofilesctl --help 2>&1) || help=
if grep -Eq '^[[:space:]]+launch([[:space:]]|$)' <<< "$help"; then
  exec powerprofilesctl launch --profile performance --appid net.hlgr.ksp15 --reason "Playing KSP" -- "${command[@]}"
fi

# Serialize legacy profile changes across launches of this installation.
exec 9>"$root/logs/power-profile.lock"
flock 9
if ! previous=$(powerprofilesctl get) || [[ -z "$previous" ]]; then
  echo "Cannot read the current power profile; starting without changing it."
  exec "${command[@]}" 9>&-
fi
if [[ $previous == performance ]]; then
  exec "${command[@]}" 9>&-
fi

restore_profile() {
  local current
  if current=$(powerprofilesctl get) && [[ $current != performance ]]; then
    return
  fi
  powerprofilesctl set "$previous" || echo "Could not restore power profile: $previous" >&2
}
trap restore_profile EXIT
child=
stop_game() {
  local signal=$1 status=$2
  trap '' HUP INT TERM
  if [[ -n $child ]]; then
    kill -s "$signal" "$child" 2>/dev/null || true
    wait "$child" || true
  fi
  exit "$status"
}
trap 'stop_game HUP 129' HUP
trap 'stop_game TERM 130' INT
trap 'stop_game TERM 143' TERM
powerprofilesctl set performance || echo "Could not request the performance profile." >&2
"${command[@]}" 9>&- <&0 &
child=$!
wait "$child"
