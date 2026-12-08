#!/usr/bin/env bash
# Renders docs/hero.html to docs/hero.png (needs Google Chrome).
set -euo pipefail
cd "$(dirname "$0")"
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
"$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=2 \
  --window-size=1600,900 --screenshot="$PWD/hero.png" "file://$PWD/hero.html" >/dev/null 2>&1
echo "docs/hero.png: $(sips -g pixelWidth -g pixelHeight hero.png | awk '/pixel/ {printf "%s ", $2}')"
