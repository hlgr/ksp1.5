#!/usr/bin/env bash
set -Eeuo pipefail
trap 'echo "Installation failed at line $LINENO; original Steam game is unchanged." >&2' ERR
[[ $EUID -ne 0 ]] || { echo "Run without sudo."; exit 1; }
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
lock="$script_dir/ksp15.lock.ckan"
[[ -s "$lock" ]] || { echo "No reviewed version lock. Do not install this candidate yet."; exit 1; }
source_dir="${1:-}"
target="$HOME/.local/share/ksp15/game"
if [[ -z "$source_dir" ]]; then
  for root in "$HOME/.local/share/Steam" "$HOME/.steam/steam" "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam"; do
    candidate="$root/steamapps/common/Kerbal Space Program"
    if [[ -f "$candidate/KSP_x64.exe" ]]; then source_dir="$candidate"; break; fi
    if [[ -f "$root/steamapps/libraryfolders.vdf" ]]; then
      while IFS= read -r lib; do
        candidate="$lib/steamapps/common/Kerbal Space Program"
        if [[ -f "$candidate/KSP_x64.exe" ]]; then source_dir="$candidate"; break 2; fi
      done < <(awk -F '"' '$2=="path" {print $4}' "$root/steamapps/libraryfolders.vdf")
    fi
  done
fi
[[ -n "$source_dir" && -f "$source_dir/KSP_x64.exe" && -d "$source_dir/GameData/Squad" ]] || { echo "Install Windows KSP via Steam Proton first, or pass its directory."; exit 1; }
source_dir=$(realpath "$source_dir")
grep -q '1\.12\.5' "$source_dir/readme.txt" || { echo "KSP 1.12.5 required."; exit 1; }
[[ -d "$source_dir/GameData/SquadExpansion/MakingHistory" && -d "$source_dir/GameData/SquadExpansion/Serenity" ]] || { echo "Both DLCs must be installed."; exit 1; }
[[ -z $(find "$source_dir/GameData" -mindepth 1 -maxdepth 1 ! -name Squad ! -name SquadExpansion -print -quit) ]] || { echo "Steam source has extra GameData files. Use a clean source."; exit 1; }
if pgrep -x KSP_x64.exe >/dev/null || pgrep -x KSP.x86_64 >/dev/null; then echo "Close KSP first."; exit 1; fi
if [[ -e "$target" ]]; then
  echo "Existing KSP 1.5 installation left unchanged: $target"
  echo "No automatic updates or overwrites. Review its lock and logs before changing it."
  exit 0
fi
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
sudo apt-get update
sudo apt-get install -y curl ca-certificates python3 rsync
if ! command -v ckan >/dev/null; then
  curl -fsSL https://api.github.com/repos/KSP-CKAN/CKAN/releases/latest -o "$tmp/release.json"
  url=$(python3 -c 'import json,sys; print(next(a["browser_download_url"] for a in json.load(open(sys.argv[1]))["assets"] if a["name"].endswith("_all.deb")))' "$tmp/release.json")
  curl -fsSL "$url" -o "$tmp/ckan.deb"
  sudo apt-get install -y "$tmp/ckan.deb"
fi
mkdir -p "$(dirname "$target")"
# Keep failed attempts for diagnosis, never overwrite a previous installation.
stage=$(mktemp -d "$(dirname "$target")/staging.XXXXXX")
echo "Staging in $stage"
rsync -a --exclude=/CKAN/ --exclude=/saves/ --exclude=/KSP.log "$source_dir/" "$stage/"
mkdir -p "$stage/saves"
for folder in scenarios training; do
  [[ ! -d "$source_dir/saves/$folder" ]] || cp -a "$source_dir/saves/$folder" "$stage/saves/"
done
ckan instance add "KSP15-$(basename "$stage")" "$stage"
ckan update --gamedir "$stage"
printf 'y\n' | ckan install --gamedir "$stage" --no-recommends -c "$lock" 2>&1 | tee "$stage/install.log"
python3 - "$stage/CKAN/registry.json" "$lock" <<'PY'
import json,sys
reg=json.load(open(sys.argv[1]))["installed_modules"]
pack=json.load(open(sys.argv[2]))
expected={d["name"]:d["version"] for d in pack["depends"]}
actual={k:v["source_module"]["version"] for k,v in reg.items()
        if k != pack["identifier"] and v["source_module"].get("kind") != "dlc"}
if expected != actual:
    raise SystemExit("Installed versions differ from reviewed lock; refusing to publish installation")
PY
cp "$lock" "$stage/ksp15.lock.ckan"
# Keep the registered staging path valid; the stable path is a symlink.
ln -sT "$stage" "$target"
echo "Installed at $target. Original Steam installation unchanged."
