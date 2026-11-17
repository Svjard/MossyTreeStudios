#!/usr/bin/env bash
# Fetch the official Sixtyfour font locally for the user's Godot installation.
# The project archive intentionally does not bundle font binaries.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p assets/fonts
curl --globoff --fail --location --show-error \
  'https://raw.githubusercontent.com/google/fonts/main/ofl/sixtyfour/Sixtyfour%5BBLED%2CSCAN%5D.ttf' \
  --output assets/fonts/Sixtyfour.ttf
echo 'Sixtyfour font installed at assets/fonts/Sixtyfour.ttf'
echo 'Restart/reimport the Godot project if it was already open.'
