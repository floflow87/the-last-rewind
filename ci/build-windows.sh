#!/usr/bin/env bash
# Produces the Windows build (single .exe, data embedded) for itch.io. Used by GitHub Actions.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
project="$PWD"
version=4.7.2
tag="${version}-stable"
stem="Godot_v${tag}"
cache="${GODOT_WEB_CACHE:-${XDG_CACHE_HOME:-$HOME/.cache}/the-last-rewind}/$tag"
template_dir="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${version}.stable"
mkdir -p "$cache" "$template_dir"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
base="https://github.com/godotengine/godot-builds/releases/download/$tag"

download() {
  local url="$1" sha="$2" dest="$3"
  curl --fail --silent --show-error --location --retry 3 --connect-timeout 20 --max-time 300 "$url" -o "$dest"
  printf '%s  %s\n' "$sha" "$dest" | sha256sum --check
}

if [[ -n "${GODOT_BIN:-}" ]]; then
  godot="$GODOT_BIN"
else
  godot="$cache/${stem}_linux.x86_64"
  if [[ ! -x "$godot" ]]; then
    download "$base/${stem}_linux.x86_64.zip" \
      cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4 "$work/engine.zip"
    unzip -q "$work/engine.zip" -d "$work"
    install -m 755 "$work/${stem}_linux.x86_64" "$godot"
  fi
fi
[[ "$("$godot" --version)" == "${version}.stable."* ]]

if [[ ! -s "$cache/windows_release_x86_64.exe" ]]; then
  archive="$work/templates.tpz"
  download "$base/${stem}_export_templates.tpz" \
    f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011 "$archive"
  unzip -p "$archive" templates/windows_release_x86_64.exe > "$work/windows_release_x86_64.exe"
  test -s "$work/windows_release_x86_64.exe"
  mv "$work/windows_release_x86_64.exe" "$cache/"
fi
install -m 644 "$cache/windows_release_x86_64.exe" "$template_dir/windows_release_x86_64.exe"

export GODOT_SILENCE_ROOT_WARNING=1
"$godot" --headless --path "$project" --import 2>&1 | tail -n 5
mkdir -p "$project/dist_win"
# l'icône de l'exe demande rcedit (absent sous Linux) : Godot le signale, l'export reste valable
"$godot" --headless --path "$project" --export-release Windows "$project/dist_win/TheLastRewind.exe" 2>&1 | tee "$work/export.log"
if grep -Eq '^[[:space:]]*SCRIPT ERROR:' "$work/export.log"; then
  echo "Godot reported script errors during export" >&2
  exit 1
fi
test -s "$project/dist_win/TheLastRewind.exe"
