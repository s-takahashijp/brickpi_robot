# Sourced by the scripts in this directory: finds the Flutter SDK and the pub executables.
# shellcheck shell=bash

# The Flutter SDK's bin directory, when flutter/dart are not on PATH already.
if ! command -v flutter >/dev/null 2>&1; then
  for candidate in "${FLUTTER_ROOT:-}" /opt/flutter "$HOME/flutter" "$HOME/development/flutter"; do
    if [ -n "$candidate" ] && [ -x "$candidate/bin/flutter" ]; then
      export PATH="$candidate/bin:$PATH"
      break
    fi
  done
fi
command -v flutter >/dev/null 2>&1 || {
  echo "Flutter SDK not found. Put its bin directory on PATH or set FLUTTER_ROOT." >&2
  exit 1
}

# Executables installed with "dart pub global activate" (protoc-gen-dart).
export PATH="$HOME/.pub-cache/bin:$PATH"

# The Flutter SDK is a git checkout, and its tools call git on it. When the SDK belongs to
# another user (a shared install such as /opt/flutter), git refuses with "detected dubious
# ownership". Allow that one directory for this process only; no git configuration is written.
_flutter_bin="$(command -v flutter)"
_sdk_root="$(cd "$(dirname "$(readlink -f "$_flutter_bin")")/.." && pwd)"
if [ -d "$_sdk_root/.git" ] && [ ! -O "$_sdk_root" ] && [ -z "${GIT_CONFIG_COUNT:-}" ]; then
  export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=safe.directory GIT_CONFIG_VALUE_0="$_sdk_root"
fi
unset _flutter_bin _sdk_root

# No usage reports from build scripts.
export FLUTTER_SUPPRESS_ANALYTICS=true
