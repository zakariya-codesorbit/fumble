#!/usr/bin/env bash
# Auto-bump build number, then build a release IPA for App Store / TestFlight.
#
# Usage:
#   ./scripts/build_ios_release.sh
#   BUMP_NAME=patch ./scripts/build_ios_release.sh   # also bumps 1.0.0 → 1.0.1
#   SKIP_BUMP=1 ./scripts/build_ios_release.sh       # build without bumping
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ "${SKIP_BUMP:-0}" != "1" ]]; then
  "$ROOT/scripts/bump_build.sh"
fi

version_line="$(grep -E '^version:' pubspec.yaml | head -1)"
echo "Building iOS release from ${version_line}"

flutter build ipa --release "$@"

echo ""
echo "IPA output under build/ios/ipa/"
ls -la build/ios/ipa/*.ipa 2>/dev/null || true
