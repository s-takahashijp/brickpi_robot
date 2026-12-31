#!/usr/bin/env bash
# Regenerates the Dart code for the API contract (proto/brickpi_nav_api/nav.proto)
# into lib/src/generated/. Never edit the generated files by hand.
#
# Needs: protoc (3.21 or newer) and the Dart plugin, installed once with
#   dart pub global activate protoc_plugin 25.1.0
set -euo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROTO_DIR="${PROTO_DIR:-$APP_DIR/../proto/brickpi_nav_api}"
OUT_DIR="$APP_DIR/lib/src/generated"
# shellcheck source=tool/_env.sh
source "$APP_DIR/tool/_env.sh"

command -v protoc >/dev/null 2>&1 || { echo "protoc not found" >&2; exit 1; }
command -v protoc-gen-dart >/dev/null 2>&1 || {
  echo "protoc-gen-dart not found. Run: dart pub global activate protoc_plugin 25.1.0" >&2
  exit 1
}
[ -f "$PROTO_DIR/nav.proto" ] || { echo "nav.proto not found in $PROTO_DIR" >&2; exit 1; }

# Generate next to the target first, so that a failed run leaves the old code in place.
TMP_DIR="$APP_DIR/.dart_tool/gen_proto.$$"
rm -rf "$TMP_DIR"
mkdir -p "$TMP_DIR"
trap 'rm -rf "$TMP_DIR"' EXIT
protoc --proto_path="$PROTO_DIR" --dart_out="grpc:$TMP_DIR" "$PROTO_DIR/nav.proto"

rm -rf "$OUT_DIR"
mv "$TMP_DIR" "$OUT_DIR"
echo "Generated in $OUT_DIR:"
ls -1 "$OUT_DIR"
