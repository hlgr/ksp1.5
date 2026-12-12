#!/usr/bin/env bash
set -euo pipefail

[[ $EUID -ne 0 ]] || { echo "Run without sudo." >&2; exit 1; }

sudo apt-get update
sudo apt-get install -y curl ca-certificates mono-runtime mono-libraries libgdiplus

version=1.36.4
digest=7748082cdfcf2dbb5f502261b18afc85003193894c60427d04b0ac7a8dfef7de
ckan_dir="$HOME/.local/share/ksp15/ckan/$version"
bin_dir="$HOME/.local/bin"
trust="$HOME/.config/.mono/new-certs/Trust"
mkdir -p "$ckan_dir" "$bin_dir" "$(dirname -- "$trust")"

# ln -T never follows an existing Trust directory. Preserve custom stores.
if ! ln -sT /etc/ssl/certs "$trust" 2>/dev/null; then
  [[ -e "$trust" || -L "$trust" ]] || { echo "Cannot create Mono trust store: $trust" >&2; exit 1; }
  if [[ $(readlink -- "$trust") != /etc/ssl/certs ]]; then
    echo "Keeping existing Mono trust store: $trust" >&2
  fi
fi

if [[ ! -f "$ckan_dir/ckan.exe" ]] ||
  ! printf '%s  %s\n' "$digest" "$ckan_dir/ckan.exe" | sha256sum --status -c -; then
  download=$(mktemp "$ckan_dir/.download.XXXXXX")
  trap 'rm -f -- "$download"' EXIT
  curl -fsSL --retry 3 "https://github.com/KSP-CKAN/CKAN/releases/download/v$version/ckan.exe" -o "$download"
  printf '%s  %s\n' "$digest" "$download" | sha256sum -c -
  mv -fT -- "$download" "$ckan_dir/ckan.exe"
fi

wrapper=$(mktemp "$bin_dir/.ckan.XXXXXX")
trap 'rm -f -- "$wrapper"' EXIT
cat > "$wrapper" <<'WRAPPER'
#!/usr/bin/env bash
exec mono "$HOME/.local/share/ksp15/ckan/1.36.4/ckan.exe" "$@"
WRAPPER
chmod 755 "$wrapper"
if ! cmp -s -- "$wrapper" "$bin_dir/ckan" || [[ ! -x "$bin_dir/ckan" ]]; then
  mv -fT -- "$wrapper" "$bin_dir/ckan"
fi
"$bin_dir/ckan" version
