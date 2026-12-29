#!/usr/bin/env bash
# LongLast — Push signed Android APK to itch.io via butler
# Usage: ./scripts/deploy_itch.sh path/to/longlast-v1.0.0.apk yourname/longlast 1.0.0
set -euo pipefail

APK_PATH="${1:-}"
ITCH_TARGET="${2:-}"
VERSION="${3:-1.0.0}"
CHANNEL="android"

if [[ -z "$APK_PATH" || -z "$ITCH_TARGET" ]]; then
  echo "Usage: $0 <apk-file> <username/game-slug> [version]"
  echo "Example: $0 dist/longlast-love2d.apk yourname/longlast 1.0.0"
  exit 1
fi

if [[ ! -f "$APK_PATH" ]]; then
  echo "ERROR: APK file not found: $APK_PATH"
  exit 1
fi

if [[ "$APK_PATH" != *.apk ]]; then
  echo "ERROR: itch.io requires an .apk file (not .aab)."
  exit 1
fi

if ! command -v butler >/dev/null 2>&1; then
  echo "ERROR: butler is not installed. Download from https://itch.io/docs/butler/installing.html"
  exit 1
fi

echo "Pushing $APK_PATH -> ${ITCH_TARGET}:${CHANNEL} (version ${VERSION})..."
butler push "$APK_PATH" "${ITCH_TARGET}:${CHANNEL}" --userversion "$VERSION"
echo "Done! Remember to check the 'Android' platform box on your itch.io Edit Game page."
