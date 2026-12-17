#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
configuration=debug
if [[ "${1:-}" == --release ]]; then configuration=release; fi
swift build -c "$configuration"
bin="$(swift build -c "$configuration" --show-bin-path)"
stage="$(mktemp -d .build/package.XXXXXX)"
trap 'rm -rf "$stage"' EXIT
app="$stage/DeepDrop.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/DeepDrop" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp Resources/AppIcon.icns "$app/Contents/Resources/"
codesign --force --sign "${CODE_SIGN_IDENTITY:--}" --entitlements Resources/DeepDrop.entitlements "$app"
codesign --verify --strict "$app"
if [[ -e DeepDrop.app ]]; then mv DeepDrop.app "$stage/previous.app"; fi
if ! mv "$app" DeepDrop.app; then
  if [[ -d "$stage/previous.app" ]]; then mv "$stage/previous.app" DeepDrop.app; fi
  exit 1
fi
echo "Built DeepDrop.app ($configuration)"
