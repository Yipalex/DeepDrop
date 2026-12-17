#!/bin/bash
set -eu
cd "$(dirname "$0")"
open "$PWD/DeepDrop.app" --args "$@"
