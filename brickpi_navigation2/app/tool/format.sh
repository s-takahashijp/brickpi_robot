#!/usr/bin/env bash
# Formats the hand-written Dart code (page width: see analysis_options.yaml).
# The generated code in lib/src/generated/ is left alone.
#
#   tool/format.sh           format in place
#   tool/format.sh --check   only say which files would change (exit code 1 if any)
set -euo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=tool/_env.sh
source "$APP_DIR/tool/_env.sh"
cd "$APP_DIR"

HAND_WRITTEN=(lib/main.dart test)
for entry in lib/src/*; do
  [ "$entry" = "lib/src/generated" ] || HAND_WRITTEN+=("$entry")
done

if [ "${1:-}" = "--check" ]; then
  dart format --output=none --set-exit-if-changed "${HAND_WRITTEN[@]}"
else
  dart format "${HAND_WRITTEN[@]}"
fi
