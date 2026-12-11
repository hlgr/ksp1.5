#!/usr/bin/env bash
set -Eeuo pipefail
trap 'echo "Installation failed at line $LINENO. Check CKAN output." >&2' ERR
[[ $EUID -ne 0 ]] || { echo "Run without sudo."; exit 1; }
repo="https://raw.githubusercontent.com/hlgr/ksp1.5/main"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
ksp="${1:-}"
if [[ -z "$ksp" ]]; then
  for root in "$HOME/.local/share/Steam" "$HOME/.steam/steam" "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam"; do
    for lib in "$root"; do
      candidate="$lib/steamapps/common/Kerbal Space Program"
      if [[ -f "$candidate/KSP_x64.exe" ]]; then ksp="$candidate"; break 2; fi
    done
    if [[ -f "$root/steamapps/libraryfolders.vdf" ]]; then
      while IFS= read -r lib; do
        candidate="$lib/steamapps/common/Kerbal Space Program"
        if [[ -f "$candidate/KSP_x64.exe" ]]; then ksp="$candidate"; break 2; fi
      done < <(awk -F '"' '$2=="path" {print $4}' "$root/steamapps/libraryfolders.vdf")
    fi
  done
fi
[[ -n "$ksp" && -f "$ksp/KSP_x64.exe" && -d "$ksp/GameData" ]] || { echo 'Install Windows KSP via Steam Proton first, or pass its directory.'; exit 1; }
ksp=$(realpath "$ksp")
grep -q '1\.12\.5' "$ksp/readme.txt" || { echo 'KSP 1.12.5 required.'; exit 1; }
if pgrep -x KSP_x64.exe >/dev/null || pgrep -x KSP.x86_64 >/dev/null; then echo 'Close KSP first.'; exit 1; fi
echo "Target: $ksp"
if ! command -v ckan >/dev/null || ! command -v curl >/dev/null || ! command -v python3 >/dev/null; then
  sudo apt update
  sudo apt install -y curl python3 ca-certificates
fi
if ! command -v ckan >/dev/null; then
  url=$(curl -fsSL https://api.github.com/repos/KSP-CKAN/CKAN/releases/latest | python3 -c 'import json,sys; print(next(a["browser_download_url"] for a in json.load(sys.stdin)["assets"] if a["name"].endswith("_all.deb")))')
  curl -fsSL "$url" -o "$tmp/ckan.deb"
  sudo apt install -y "$tmp/ckan.deb"
fi
backup="$HOME/.local/share/ksp15/backups/$(date +%Y%m%d-%H%M%S)-$$"
mkdir -p "$backup"
for item in saves Ships CKAN; do
  [[ ! -e "$ksp/$item" ]] || cp -a "$ksp/$item" "$backup/"
done
echo "Backup: $backup"
cd "$ksp"
# CKAN detects the current game directory; explicitly use its registered name.
if ! ckan ksp add KSP15 "$ksp"; then
  echo 'Registration already exists or failed; verifying selected path.'
fi
ckan ksp default KSP15
# Refuse to install into an unexpected registered instance.
ckan ksp list
echo "Confirm that KSP15 points to $ksp."
read -r -p 'Continue? [y/N] ' answer
[[ "$answer" =~ ^[yYjJ]$ ]] || exit 1
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
if [[ -f "$script_dir/ksp15.ckan" ]]; then cp "$script_dir/ksp15.ckan" "$tmp/pack.ckan"; else curl -fsSL "$repo/ksp15.ckan" -o "$tmp/pack.ckan"; fi
ckan update
ckan install -c "$tmp/pack.ckan" --headless --no-recommends
# Repair only shipped craft, not user saves.
if [[ -d "$ksp/Ships" ]]; then
  python3 - "$ksp/Ships" <<'PY'
import pathlib,re,sys
for p in pathlib.Path(sys.argv[1]).rglob("*.craft"):
    s=p.read_bytes()
    m=re.search(rb"(?m)^version[ \t]*=[ \t]*(\d+)\.(\d+)[^\r\n]*",s)
    if m and tuple(map(int,m.groups())) < (1,8) and b"name = ModuleControlSurface" in s:
        p.write_bytes(s[:m.start()]+b"version = 1.12.5"+s[m.end():])
PY
fi
echo 'Done. Launch KSP in Steam using Proton and -force-d3d11 -popupwindow.'
