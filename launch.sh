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
exec umu-run "$game/KSP_x64.exe" -force-d3d11 -popupwindow "$@" >>"$root/logs/launch.log" 2>&1
