#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/film dist
sources=()
for f in Sources/DeepDrop/*.swift; do
  [[ "$f" == */main.swift ]] || sources+=("$f")
done
swiftc -O "${sources[@]}" Tools/Film/main.swift -o .build/film/render
.build/film/render | ffmpeg -loglevel error -y -f rawvideo -pix_fmt bgra -s 1080x1080 -r 60 -i - \
  -c:v libx264 -crf 15 -preset fast -pix_fmt yuv420p -movflags +faststart dist/DeepDrop-Glass.mp4
