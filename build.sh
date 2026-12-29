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
mkdir -p "$app/Contents/Frameworks"
ditto "$bin/Sparkle.framework" "$app/Contents/Frameworks/Sparkle.framework"
cp .build/artifacts/deepdrop/Sparkle/LICENSE "$app/Contents/Resources/Sparkle-LICENSE"
cp "$bin/DeepDrop" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp Resources/AppIcon.icns "$app/Contents/Resources/"
codesign --force --sign "${CODE_SIGN_IDENTITY:--}" --entitlements Resources/DeepDrop.entitlements "$app"
codesign --verify --deep --strict "$app"
if [[ -n "${OUTPUT_DIR:-}" ]]; then
  mkdir -p "$OUTPUT_DIR"
  if [[ -e "$OUTPUT_DIR/DeepDrop.app" ]]; then echo "Output already exists" >&2; exit 1; fi
  mv "$app" "$OUTPUT_DIR/DeepDrop.app"
  exit 0
fi
if [[ -e DeepDrop.app ]]; then mv DeepDrop.app "$stage/previous.app"; fi
if ! mv "$app" DeepDrop.app; then
  if [[ -d "$stage/previous.app" ]]; then mv "$stage/previous.app" DeepDrop.app; fi
  exit 1
fi
echo "Built DeepDrop.app ($configuration)"
