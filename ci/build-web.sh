#!/usr/bin/env bash
# Produces a standalone Godot Web build. Shared by GitHub Actions and Render.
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
restore() {
  # les réglages d'import d'origine reviennent : seule la version navigateur est compressée
  if [[ -s "$work/imports.tar" ]]; then tar -xf "$work/imports.tar" -C "$project"; fi
  rm -rf "$work"
}
trap restore EXIT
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

if [[ ! -s "$cache/web_nothreads_release.zip" ]]; then
  archive="$work/templates.tpz"
  if [[ -n "${GODOT_TEMPLATES_ARCHIVE:-}" ]]; then
    archive="$GODOT_TEMPLATES_ARCHIVE"
    printf '%s  %s\n' f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011 "$archive" | sha256sum --check
  else
    download "$base/${stem}_export_templates.tpz" \
      f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011 "$archive"
  fi
  unzip -p "$archive" templates/web_nothreads_release.zip > "$work/web_nothreads_release.zip"
  unzip -tq "$work/web_nothreads_release.zip"
  mv "$work/web_nothreads_release.zip" "$cache/"
fi
install -m 644 "$cache/web_nothreads_release.zip" "$template_dir/web_nothreads_release.zip"

run_godot() {
  local label="$1"
  shift
  GODOT_SILENCE_ROOT_WARNING=1 "$godot" --headless --path "$project" "$@" 2>&1 | tee "$work/$label.log"
  if grep -Eq '^[[:space:]]*(SCRIPT ERROR|ERROR):' "$work/$label.log"; then
    echo "Godot reported errors during $label" >&2
    return 1
  fi
}

# Navigateur : le jeu entier tient en mémoire et itch.io limite la taille. Les grandes planches passent en WebP
# de haute qualité (1,26 Go -> 0,52 Go) ; la version Windows garde les images sans perte.
( cd "$project" && find assets -name '*.png' -size +150k -print0 ) |
  while IFS= read -r -d '' f; do if [[ -f "$project/$f.import" ]]; then printf '%s\0' "$f.import"; fi; done > "$work/imports.lst"
tar -cf "$work/imports.tar" -C "$project" --null -T "$work/imports.lst"
( cd "$project" && xargs -0 sed -i 's/^compress\/mode=0\r\{0,1\}$/compress\/mode=1/;s/^compress\/lossy_quality=.*/compress\/lossy_quality=0.88/' < "$work/imports.lst" )
run_godot import --import
mkdir -p "$project/dist"
run_godot export --export-release Web "$project/dist/index.html"
# numéro de version lu par le jeu (Options > Version) pour savoir s'il existe plus récent
ver="$(sed -n 's/^const GAME_VERSION := "\(.*\)"$/\1/p' "$project/scripts/globals.gd")"
printf '{"version": "%s"}\n' "$ver" > "$project/dist/version.json"
for asset in index.html index.js index.wasm index.pck version.json; do
  test -s "$project/dist/$asset"
done
