#!/usr/bin/env bash
set -euo pipefail

version=4.7.2
release="${version}-stable"
base="https://github.com/godotengine/godot-builds/releases/download/$release"
install_dir="$RUNNER_TEMP/godot"
mkdir -p "$install_dir/bin"

download() {
  curl --fail --silent --show-error --location --retry 3 "$base/$1" --output "$2"
}

case "$RUNNER_OS" in
  Linux)
    binary="Godot_v${release}_linux.x86_64"
    download "$binary.zip" "$install_dir/editor.zip"
    unzip -q "$install_dir/editor.zip" -d "$install_dir"
    ln -s "$install_dir/$binary" "$install_dir/bin/godot"
    data_dir="${XDG_DATA_HOME:-$HOME/.local/share}/godot"
    ;;
  macOS)
    download "Godot_v${release}_macos.universal.zip" "$install_dir/editor.zip"
    ditto -x -k "$install_dir/editor.zip" "$install_dir"
    ln -s "$install_dir/Godot.app/Contents/MacOS/Godot" "$install_dir/bin/godot"
    data_dir="$HOME/Library/Application Support/Godot"
    ;;
  *) echo "Unsupported runner: $RUNNER_OS" >&2; exit 1 ;;
esac

"$install_dir/bin/godot" --version
echo "$install_dir/bin" >> "$GITHUB_PATH"

if [[ -n "${GODOT_TEMPLATES:-}" ]]; then
  template_dir="$data_dir/export_templates/$version.stable"
  mkdir -p "$template_dir"
  archive="$install_dir/templates.tpz"
  download "Godot_v${release}_export_templates.tpz" "$archive"
  case "$GODOT_TEMPLATES" in
    android) unzip -jq "$archive" 'templates/android_*' 'templates/icudt_godot.dat' 'templates/version.txt' -d "$template_dir" ;;
    ios) unzip -jq "$archive" 'templates/ios.zip' 'templates/icudt_godot.dat' 'templates/version.txt' -d "$template_dir" ;;
    web) unzip -jq "$archive" 'templates/web_nothreads_*.zip' 'templates/icudt_godot.dat' 'templates/version.txt' -d "$template_dir" ;;
    *) echo "Unknown template platform: $GODOT_TEMPLATES" >&2; exit 1 ;;
  esac
fi
