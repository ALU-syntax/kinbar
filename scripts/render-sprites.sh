#!/bin/sh
# Renders a sprite sheet PNG for every bundled pet into docs/assets/pets/.
#   scripts/render-sprites.sh [--height 60] [--pets path/to/your/pets]
set -eu
cd "$(dirname "$0")/.."
swift run -c release kinbar-sprites docs/assets/pets "$@"
