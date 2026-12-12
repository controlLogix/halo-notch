#!/bin/zsh
# Convert the transparent master into all macOS 1x and 2x representations.
set -euo pipefail
cd "${0:A:h}/.."
mkdir -p build
work=$(mktemp -d build/icon.XXXXXXXX)
trap 'rm -r "$work"' EXIT
icons="$work/Halo.iconset"
mkdir "$icons"
for points in 16 32 128 256 512; do
  for scale in 1 2; do
    suffix=""
    if (( scale == 2 )); then suffix="@2x"; fi
    pixels=$((points * scale))
    sips -z "$pixels" "$pixels" Resources/Brand/Eclipse.png --out "$icons/icon_${points}x${points}${suffix}.png" >/dev/null
  done
done
iconutil -c icns "$icons" -o build/Halo.icns
