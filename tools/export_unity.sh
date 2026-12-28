#!/usr/bin/env bash
# Exports the Unity project into the Flutter app.
#
# Usage: UNITY=/path/to/Unity tools/export_unity.sh android|ios
# Needs Unity 6000.3.31f1 with a signed-in licence and that platform's module.
# iOS exports need a Mac to build afterwards.
set -euo pipefail
: "${UNITY:?set UNITY to the editor executable}"
case "${1:-}" in
  android) target=Android ;;
  ios) target=iOS ;;
  *) echo "usage: $0 android|ios" >&2; exit 2 ;;
esac
root="$(cd "$(dirname "$0")/.." && pwd)"
"$UNITY" -batchmode -nographics -quit -projectPath "$root/unity" -buildTarget "$target" \
  -executeMethod OdaWSala.EditorTools.FlatBuild.Export -exportPath "$root/app/$1/unityLibrary" -logFile -
echo "Exported. Now: cd app && flutter run --dart-define=UNITY=true"
