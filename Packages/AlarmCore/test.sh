#!/bin/sh
# Runs the AlarmCore test suite. The extra flags keep SwiftPM working inside sandboxed shells.
set -e
cd "$(dirname "$0")"
CACHE="${OMAC_CACHE_DIR:-${TMPDIR:-/tmp}}/swiftpm"
export CLANG_MODULE_CACHE_PATH="$CACHE/clang-modules"
exec swift test --disable-sandbox \
  --cache-path "$CACHE/cache" --config-path "$CACHE/config" --security-path "$CACHE/security" "$@"
