#!/bin/bash
# Build locally. Publish both files in one stable GitHub release.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "$(uname -m)" == arm64 ]] || { echo "The public channel requires Apple Silicon" >&2; exit 1; }
mkdir -p .build dist
stage="$(mktemp -d .build/update.XXXXXX)"
OUTPUT_DIR="$stage" bash build.sh --release
app="$stage/DeepDrop.app"
version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
dest="dist/update-$version"
[[ ! -e "$dest" ]] || { echo "$dest already exists" >&2; exit 1; }
out="$stage/release"
mkdir "$out"
archive="DeepDrop-$version-arm64.zip"
ditto -c -k --keepParent --norsrc --noextattr "$app" "$out/$archive"
url="https://github.com/Yipalex/DeepDrop/releases/download/v$version/"
.build/artifacts/deepdrop/Sparkle/bin/generate_appcast --account com.ximo.deepdrop \
  --download-url-prefix "$url" "$out"
swift Tools/verify-feed.swift "$out" "$app/Contents/Info.plist"
mv "$out" "$dest"
echo "Upload $dest/$archive and $dest/appcast.xml to v$version"
