#!/usr/bin/env bash
set -Eeuo pipefail
trap 'echo "Installation failed at line $LINENO; GOG source installers is unchanged." >&2' ERR
[[ $EUID -ne 0 ]] || { echo "Run without sudo."; exit 1; }
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
lock="$script_dir/ksp15.lock.ckan"
[[ -s "$lock" ]] || { echo "No reviewed version lock. Do not install this candidate yet."; exit 1; }
root="$HOME/.local/share/ksp15"
target="$root/game"
installers="${1:-$HOME/Downloads}"
[[ -d "$installers" ]] || { echo "Place the Windows GOG installers and all .bin files in $installers"; exit 1; }
installers=$(realpath "$installers")
# Exactly one installer for each product; reject ambiguous versions.
shopt -s nullglob nocaseglob
base=() making=() breaking=()
for file in "$installers"/setup_kerbal_space_program*.exe; do
  case "${file,,}" in
    *making_history*) making+=("$file");;
    *breaking_ground*) breaking+=("$file");;
    *) base+=("$file");;
  esac
done
[[ ${#base[@]} == 1 && ${#making[@]} == 1 && ${#breaking[@]} == 1 ]] || { echo "Expected exactly one Windows GOG installer for KSP, Making History and Breaking Ground."; exit 1; }
for file in "${base[0]}" "${making[0]}" "${breaking[0]}"; do
  [[ "$(basename "$file")" == *1.12.5* ]] || { echo "All installers must be KSP 1.12.5: $file"; exit 1; }
done
if pgrep -x KSP_x64.exe >/dev/null || pgrep -x KSP.x86_64 >/dev/null; then echo "Close KSP first."; exit 1; fi
if [[ -e "$target" || -L "$target" ]]; then
  echo "Existing KSP 1.5 installation left unchanged: $target"
  echo "No automatic updates or overwrites. Review its lock and logs before changing it."
  exit 0
fi
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
bash "$script_dir/ksp_ubuntu_first.sh"
ckan="$HOME/.local/bin/ckan"
sudo apt-get install -y curl ca-certificates python3 rsync innoextract libvulkan1 vulkan-tools
# Install official Ubuntu 26.04 UMU packages; no Steam dependency.
umu_ver=1.4.4
umu_url="https://github.com/Open-Wine-Components/umu-launcher/releases/download/$umu_ver"
if ! command -v umu-run >/dev/null || ! umu-run --version 2>&1 | grep -Fq "$umu_ver"; then
  for pkg in "python3-umu-launcher_${umu_ver}-1_amd64_ubuntu-resolute.deb" "umu-launcher_${umu_ver}-1_all_ubuntu-resolute.deb"; do
    curl -fsSL "$umu_url/$pkg" -o "$tmp/$pkg"
  done
  sudo apt-get install -y "$tmp/python3-umu-launcher_${umu_ver}-1_amd64_ubuntu-resolute.deb" "$tmp/umu-launcher_${umu_ver}-1_all_ubuntu-resolute.deb"
fi
command -v umu-run >/dev/null
vulkaninfo --summary >"$tmp/vulkan.log" 2>&1 || { cat "$tmp/vulkan.log"; echo "Vulkan unavailable; check graphics drivers."; exit 1; }
mkdir -p "$(dirname "$target")"
# Keep failed attempts for diagnosis, never overwrite a previous installation.
stage=$(mktemp -d "$(dirname "$target")/staging.XXXXXX")
echo "Staging in $stage"
# Extract each owned offline installer separately and merge only game files.
for item in base making breaking; do
  case "$item" in
    base) file="${base[0]}";;
    making) file="${making[0]}";;
    breaking) file="${breaking[0]}";;
  esac
  out="$tmp/$item"
  mkdir -p "$out"
  innoextract --gog --extract --output-dir "$out" "$file"
  if [[ "$item" == base ]]; then
    mapfile -d '' -t found < <(find "$out" -type f -name KSP_x64.exe -print0)
    [[ ${#found[@]} == 1 ]] || { echo "Cannot identify unique extracted KSP game directory."; exit 1; }
    src=$(dirname "${found[0]}")
  else
    mapfile -d '' -t found < <(find "$out" -type d -name GameData -print0)
    [[ ${#found[@]} == 1 ]] || { echo "Cannot identify extracted DLC game directory."; exit 1; }
    src=$(dirname "${found[0]}")
  fi
  rsync -a --exclude=/CKAN/ --exclude=/KSP.log "$src/" "$stage/"
  rm -rf -- "$out"
done
[[ -f "$stage/KSP_x64.exe" && -d "$stage/GameData/Squad" ]] || { echo "Base extraction incomplete."; exit 1; }
grep -q '1\.12\.5' "$stage/readme.txt" || { echo "KSP 1.12.5 required."; exit 1; }
[[ -d "$stage/GameData/SquadExpansion/MakingHistory" && -d "$stage/GameData/SquadExpansion/Serenity" ]] || { echo "Both DLCs must be extracted."; exit 1; }
[[ -z $(find "$stage/GameData" -mindepth 1 -maxdepth 1 ! -name Squad ! -name SquadExpansion -print -quit) ]] || { echo "Unexpected GameData content."; exit 1; }
mkdir -p "$stage/saves"
"$ckan" instance add "KSP15-$(basename "$stage")" "$stage"
"$ckan" update --gamedir "$stage"
# Match the exact replay order proven in CI.
for id in Scatterer-sunflare Scatterer-config; do
  version=$(python3 -c 'import json,sys; print(next(d["version"] for d in json.load(open(sys.argv[1]))["depends"] if d["name"] == sys.argv[2]))' "$lock" "$id")
  printf 'y\n' | "$ckan" install --gamedir "$stage" --no-recommends "$id=$version" 2>&1 | tee -a "$stage/install.log"
done
printf 'y\n' | "$ckan" install --gamedir "$stage" --no-recommends -c "$lock" 2>&1 | tee -a "$stage/install.log"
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
# Fetch exact candidate GE-Proton version and verify upstream checksum.
proton_ver=GE-Proton11-17
proton_dir="$root/proton/$proton_ver"
asset="$proton_ver-x86_64"
proton_url="https://github.com/GloriousEggroll/proton-ge-custom/releases/download/$proton_ver"
if [[ ! -x "$proton_dir/proton" ]]; then
  curl -fsSL "$proton_url/$asset.tar.gz" -o "$tmp/$asset.tar.gz"
  curl -fsSL "$proton_url/$asset.sha512sum" -o "$tmp/$asset.sha512sum"
  digest=$(awk 'NR==1 {print $1}' "$tmp/$asset.sha512sum")
  [[ "$digest" =~ ^[0-9a-fA-F]{128}$ ]] || { echo "Invalid Proton checksum."; exit 1; }
  printf '%s  %s\n' "$digest" "$tmp/$asset.tar.gz" | sha512sum -c -
  mkdir -p "$root/proton"
  unpack=$(mktemp -d "$root/proton/unpack.XXXXXX")
  tar -xzf "$tmp/$asset.tar.gz" -C "$unpack" --strip-components=1
  [[ -x "$unpack/proton" ]] || { echo "Unexpected Proton archive layout."; exit 1; }
  mv -T -- "$unpack" "$proton_dir"
fi
# The GOG installers do not ship settings.cfg. Let KSP create its full
# configuration, including the terrain presets, in the new staging directory.
if [[ ! -f "$stage/settings.cfg" ]]; then
  echo "Starting the new KSP installation once to generate settings.cfg."
  echo "Wait for the main menu, then quit KSP to finish installation."
  (
    cd "$stage"
    export WINEPREFIX="$root/prefix" GAMEID=umu-default STORE=gog PROTONPATH="$proton_dir"
    if command -v nvidia-smi >/dev/null && nvidia-smi -L >/dev/null 2>&1; then
      export __NV_PRIME_RENDER_OFFLOAD=1
      export __GLX_VENDOR_LIBRARY_NAME=nvidia
      export __VK_LAYER_NV_optimus=NVIDIA_only
    fi
    exec umu-run "$stage/KSP_x64.exe" -force-d3d11
  )
fi
python3 "$script_dir/ksp_graphics.py" "$stage/settings.cfg"
install -m 755 "$script_dir/launch.sh" "$root/launch.sh"
# Keep the registered staging path valid; the stable path is a symlink.
ln -sT "$stage" "$target"
mkdir -p "$HOME/.local/share/applications"
python3 - "$root/launch.sh" "$HOME/.local/share/applications/ksp15.desktop" <<'PY'
import pathlib,sys
# Desktop entry Exec quoting; percent signs must be escaped as field codes.
path=sys.argv[1].replace("%","%%")
path=path.replace("\\","\\\\").replace('"','\\"').replace("`","\\`").replace("$","\\$")
path=path.replace("\\","\\\\")
pathlib.Path(sys.argv[2]).write_text('[Desktop Entry]\nType=Application\nName=Kerbal Space Program 1.5\nExec="'+path+'"\nIcon=applications-games\nTerminal=false\nCategories=Game;Simulation;\n',encoding='utf-8')
PY
echo "Installed at $target. Start Kerbal Space Program 1.5 from the app menu."
echo "GOG offline installers remain unchanged."
