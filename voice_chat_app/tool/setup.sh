#!/usr/bin/env bash
#
# One-time project setup.
#
#   ./tool/setup.sh
#
# Generates the android/ and ios/ folders (they are not checked in) and applies
# the microphone / networking configuration the app needs on each platform.
# Safe to re-run: every patch checks whether it has already been applied.

set -euo pipefail

cd "$(dirname "$0")/.."
PROJECT_ROOT="$(pwd)"

if ! command -v flutter >/dev/null 2>&1; then
  echo "error: flutter is not on your PATH. Install it from https://docs.flutter.dev/get-started/install"
  exit 1
fi

echo "==> Generating platform folders (android, ios)"
flutter create --platforms=android,ios --project-name voice_chat_app .

echo "==> Fetching packages"
flutter pub get

echo "==> Patching native configuration"
python3 "$PROJECT_ROOT/tool/configure_platforms.py"

echo
echo "Done. Next:"
echo "  1. start the test server:  cd server && pip install -r requirements.txt && python server.py"
echo "  2. run the app:            flutter run"
