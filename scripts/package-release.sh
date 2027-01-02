#!/usr/bin/env bash
# Build Klaw.app and write dist/Klaw.app.zip for a GitHub Release.
# Does not create or publish a release.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
bash "$ROOT/scripts/build.sh"
(
  cd "$ROOT/dist"
  rm -f Klaw.app.zip
  ditto -c -k --keepParent Klaw.app Klaw.app.zip
)
echo "ZIP=$ROOT/dist/Klaw.app.zip"
shasum -a 256 "$ROOT/dist/Klaw.app.zip"
