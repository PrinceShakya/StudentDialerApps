#!/usr/bin/env bash
# Analyze + test every package. Exits non-zero on the first failure.
set -euo pipefail
cd "$(dirname "$0")/.."
for d in packages/sd_core apps/parent apps/kiosk; do
  [ -d "$d" ] || continue
  echo "== $d"
  (cd "$d" && flutter pub get >/dev/null && flutter analyze && { [ -d test ] && flutter test || [ ! -d test ]; })
done
