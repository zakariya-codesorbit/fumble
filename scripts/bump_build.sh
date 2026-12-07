#!/usr/bin/env bash
# Bump pubspec.yaml build number (version: x.y.z+N → +N+1).
# Optionally bump marketing version with: BUMP_NAME=patch|minor|major ./scripts/bump_build.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PUBSPEC="$ROOT/pubspec.yaml"
APP_CONFIG="$ROOT/lib/core/config/app_config.dart"

line="$(grep -E '^version:' "$PUBSPEC" | head -1)"
if [[ ! "$line" =~ ^version:[[:space:]]*([0-9]+)\.([0-9]+)\.([0-9]+)\+([0-9]+) ]]; then
  echo "Could not parse version from pubspec.yaml: $line" >&2
  exit 1
fi

major="${BASH_REMATCH[1]}"
minor="${BASH_REMATCH[2]}"
patch="${BASH_REMATCH[3]}"
build="${BASH_REMATCH[4]}"

case "${BUMP_NAME:-}" in
  major) major=$((major + 1)); minor=0; patch=0 ;;
  minor) minor=$((minor + 1)); patch=0 ;;
  patch) patch=$((patch + 1)) ;;
  "") ;;
  *)
    echo "BUMP_NAME must be patch, minor, major, or empty" >&2
    exit 1
    ;;
esac

build=$((build + 1))
name="${major}.${minor}.${patch}"
new_version="${name}+${build}"

# macOS/BSD sed
sed -i '' -E "s/^version: .*/version: ${new_version}/" "$PUBSPEC"

if [[ -f "$APP_CONFIG" ]]; then
  sed -i '' -E "s/static const String appVersionName = '[^']*';/static const String appVersionName = '${name}';/" "$APP_CONFIG"
  sed -i '' -E "s/static const int appBuildNumber = [0-9]+;/static const int appBuildNumber = ${build};/" "$APP_CONFIG"
fi

echo "Bumped to ${new_version}"
