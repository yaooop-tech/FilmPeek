#!/usr/bin/env bash
# Compile the layered Icon Composer source when available. Do not ship a
# development machine's compiled catalog in the public source archives.
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in
  --export) ;;
  --bundle) test -d "$2/Contents/Resources" ;;
  *) echo "Usage: $0 --export | --bundle path/to/application.app" >&2; exit 2 ;;
esac

developer="$(xcode-select -p)"
major=0
if [[ "$developer" != */CommandLineTools ]] && xcrun --find actool >/dev/null 2>&1; then
    major="$(xcodebuild -version 2>/dev/null | awk '/^Xcode / { print int($2) }' || true)"
fi
if [[ "$1" == "--bundle" && "${major:-0}" -lt 26 ]]; then
    cp Resources/AppIcon.icns "$2/Contents/Resources/"
    echo "Using the pre-rendered FilmPeek icon."
    exit 0
fi
if [[ "${major:-0}" -lt 26 ]]; then echo "Icon export requires Xcode 26 or later." >&2; exit 1; fi

mkdir -p work
stage="$(mktemp -d "$PWD/work/icon.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
loose=default
if [[ "$1" == "--export" ]]; then loose=all; fi
xcrun actool "$PWD/Resources/AppIcon.icon" --compile "$stage" --app-icon AppIcon \
  --platform macosx --minimum-deployment-target 14.0 --target-device mac \
  --output-format human-readable-text --warnings --errors \
  --output-partial-info-plist "$stage/partial.plist" --standalone-icon-behavior "$loose"
test -s "$stage/AppIcon.icns"
test -s "$stage/Assets.car"
if [[ "$1" == "--bundle" ]]; then
    cp "$stage/AppIcon.icns" "$stage/Assets.car" "$2/Contents/Resources/"
    plutil -insert CFBundleIconName -string AppIcon "$2/Contents/Info.plist"
else
    iconutil --convert iconset "$stage/AppIcon.icns" --output "$stage/AppIcon.iconset"
    cp "$stage/AppIcon.icns" Resources/AppIcon.icns
    cp "$stage/AppIcon.iconset/icon_128x128.png" Resources/ExtensionIcon.png
    tool="$developer/../Applications/Icon Composer.app/Contents/Executables/ictool"
    for mode in Default Dark; do
        "$tool" "$PWD/Resources/AppIcon.icon" --export-image --platform macOS --rendition "$mode" \
           --width 256 --height 256 --scale 1 --output-file "$PWD/docs/images/icon-$mode.png"
    done
fi
