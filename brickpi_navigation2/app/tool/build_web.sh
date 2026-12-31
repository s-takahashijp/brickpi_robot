#!/usr/bin/env bash
# Builds the release web app and puts it where the navigation server serves it from:
#   <package>/web/   (the previous contents of that directory are replaced)
#
# Usage: tool/build_web.sh [output directory]
#
# The build contains everything the app needs at run time (the drawing engine CanvasKit and the
# Japanese font included), so it works on a home network without internet.
set -euo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${1:-$APP_DIR/../web}"
# shellcheck source=tool/_env.sh
source "$APP_DIR/tool/_env.sh"

cd "$APP_DIR"
flutter pub get
# --no-web-resources-cdn: CanvasKit is copied into the build instead of being loaded from gstatic.com.
flutter build web --release --no-web-resources-cdn

BUILD_DIR="$APP_DIR/build/web"
[ -f "$BUILD_DIR/index.html" ] && [ -f "$BUILD_DIR/main.dart.js" ] || {
  echo "The build did not produce $BUILD_DIR" >&2
  exit 1
}

# Debug symbols of the engine: large, and never requested by a browser.
find "$BUILD_DIR/canvaskit" -name '*.symbols' -delete

mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"
case "$OUT_DIR" in
  /|"$HOME"|"$APP_DIR"|"$APP_DIR"/lib*|"$BUILD_DIR")
    echo "Refusing to replace the contents of $OUT_DIR" >&2
    exit 1
    ;;
esac
find "$OUT_DIR" -mindepth 1 -delete
cp -a "$BUILD_DIR/." "$OUT_DIR/"
echo "Web app copied to $OUT_DIR ($(du -sh "$OUT_DIR" | cut -f1))"
