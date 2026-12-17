#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
icons="$tmp/AppIcon.iconset"
mkdir "$icons"
for n in 16 32 128 256 512; do
  for scale in 1 2; do
    suffix=""
    if [[ "$scale" == 2 ]]; then suffix="@2x"; fi
    sips -s format png -z "$((n*scale))" "$((n*scale))" Resources/AppIcon.png \
      --out "$icons/icon_${n}x${n}${suffix}.png" >/dev/null
  done
done
iconutil -c icns "$icons" -o Resources/AppIcon.icns
