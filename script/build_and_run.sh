#!/usr/bin/env bash
set -euo pipefail
MODE="${1:-run}"
case "$MODE" in
  run|--build-only|--install|--debug|debug|--logs|logs|--telemetry|telemetry|--verify|verify) ;;
  *) echo "usage: $0 [run|--install|--build-only|--debug|--logs|--telemetry|--verify]" >&2; exit 2 ;;
esac
if [ "$(uname -s)" != Darwin ]; then echo "FilmPeek requires macOS 14 or later." >&2; exit 1; fi
if ! xcrun --find swift >/dev/null 2>&1; then
    echo "Install Xcode or the Command Line Tools (xcode-select --install), then retry." >&2
    exit 1
fi
APP_NAME="FilmPeek"
BUNDLE_ID="com.yaooop.FilmPeek"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
mkdir -p work outputs
CONFIGURATION=debug
if [ "$MODE" = "--install" ] || [ "$MODE" = "--build-only" ]; then CONFIGURATION=release; fi
STAGE="$(mktemp -d "$ROOT_DIR/work/package.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT
if [[ "$(xcode-select -p)" == */CommandLineTools ]]; then
    # Standalone CLT installations can lack a matching SwiftPM manifest runtime.
    # Compile the two local modules directly with the same macOS target.
    BUILD_PATH="$STAGE/products"
    mkdir -p "$BUILD_PATH"
    flags=(-target "$(uname -m)-apple-macosx14.0" -swift-version 5 -parse-as-library -I "$ROOT_DIR/Sources/CSQLite" -I "$BUILD_PATH")
    if [ "$CONFIGURATION" = release ]; then flags+=(-O); else flags+=(-g -Onone); fi
    for module in FilmCore FilmShortcut; do
        input=(Sources/"$module"/*.swift)
        if [ "$module" = FilmCore ]; then input=(Sources/FilmCore/{Models,Services}/*.swift); fi
        xcrun swiftc "${flags[@]}" -whole-module-optimization -module-name "$module" -emit-module \
            -emit-module-path "$BUILD_PATH/$module.swiftmodule" -emit-object "${input[@]}" -o "$BUILD_PATH/$module.o"
    done
    xcrun swiftc "${flags[@]}" -module-name FilmPeek Sources/FilmPeek/{App,Services,Stores,Views}/*.swift \
        "$BUILD_PATH/FilmCore.o" "$BUILD_PATH/FilmShortcut.o" -o "$BUILD_PATH/FilmPeek"
else
    swift build -c "$CONFIGURATION" --scratch-path "$ROOT_DIR/work/build" --product FilmPeek
    BUILD_PATH="$(swift build -c "$CONFIGURATION" --scratch-path "$ROOT_DIR/work/build" --show-bin-path)"
fi
APP_BUNDLE="$STAGE/影分快查.app"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources/Brands"
cp "$BUILD_PATH/FilmPeek" "$APP_BUNDLE/Contents/MacOS/FilmPeek"
cp Resources/Info.plist "$APP_BUNDLE/Contents/Info.plist"
bash script/build_icon.sh --bundle "$APP_BUNDLE"
cp Resources/Brands/{imdb,douban,tomatoes,metacritic}.png Resources/Brands/SOURCES.txt "$APP_BUNDLE/Contents/Resources/Brands/"
SIGN_IDENTITY="${FILMPEEK_SIGN_IDENTITY:-}"
if [ -z "$SIGN_IDENTITY" ]; then
    SIGN_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null | awk '/Apple Development:/{if (!first) first=$2} END{print first}' || true)"
fi
if [ -n "$SIGN_IDENTITY" ] && [ "$SIGN_IDENTITY" != "-" ]; then
    EXTENSION_BUNDLE="$APP_BUNDLE/Contents/PlugIns/FilmPeekSafari.appex"
    mkdir -p "$EXTENSION_BUNDLE/Contents/MacOS" "$EXTENSION_BUNDLE/Contents/Resources"
    xcrun swiftc SafariExtension/SafariExtensionHandler.swift -parse-as-library -emit-executable -application-extension \
        -module-name FilmPeekSafari -target "$(uname -m)-apple-macosx14.0" -framework SafariServices -framework AppKit \
        -Xlinker -e -Xlinker _NSExtensionMain -o "$EXTENSION_BUNDLE/Contents/MacOS/FilmPeekSafari"
    cp SafariExtension/Info.plist "$EXTENSION_BUNDLE/Contents/Info.plist"
    cp SafariExtension/manifest.json SafariExtension/background.js "$EXTENSION_BUNDLE/Contents/Resources/"
    cp Resources/ExtensionIcon.png "$EXTENSION_BUNDLE/Contents/Resources/icon.png"
    cp Resources/AppIcon.icns "$EXTENSION_BUNDLE/Contents/Resources/AppIcon.icns"
    codesign --force --sign "$SIGN_IDENTITY" --options runtime --entitlements SafariExtension/Extension.entitlements "$EXTENSION_BUNDLE"
    echo "Safari extension included. Enable it in Safari settings."
else
    SIGN_IDENTITY="-"
    echo "Local build without Safari extension. Use keyboard search or macOS Services."
fi
codesign --force --sign "$SIGN_IDENTITY" --options runtime --identifier "$BUNDLE_ID" "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"

check_destination() {
    local path="$1"
    if [ -L "$path" ] || { [ -e "$path" ] && [ "$(plutil -extract CFBundleIdentifier raw "$path/Contents/Info.plist" 2>/dev/null || true)" != "$BUNDLE_ID" ]; }; then
        echo "Refusing to replace an unrelated app or symlink at $path" >&2
        exit 1
    fi
}
OUTPUT="$ROOT_DIR/outputs/影分快查.app"
INSTALL="/Applications/影分快查.app"
check_destination "$OUTPUT"
if [ "$MODE" = "--install" ]; then check_destination "$INSTALL"; fi
if [ "$MODE" != "--build-only" ]; then
    # Only stop this user's copy of the matching bundle, never unrelated processes.
    for pid in $(pgrep -u "$(id -u)" -x "$APP_NAME" || true); do
        exe="$(ps -p "$pid" -o comm= 2>/dev/null || true)"
        if [[ "$exe" == *.app/Contents/MacOS/FilmPeek ]] &&
            [ "$(plutil -extract CFBundleIdentifier raw "${exe%/MacOS/FilmPeek}/Info.plist" 2>/dev/null || true)" = "$BUNDLE_ID" ]; then
            kill -TERM "$pid" 2>/dev/null || true
        fi
    done
fi
if [ -d "$OUTPUT" ]; then mv "$OUTPUT" "$STAGE/previous.app"; fi
if ! mv "$APP_BUNDLE" "$OUTPUT"; then
    if [ -d "$STAGE/previous.app" ]; then mv "$STAGE/previous.app" "$OUTPUT"; fi
    exit 1
fi
RUN_BUNDLE="$OUTPUT"
if [ "$MODE" = "--install" ]; then
    # Prepare and verify before moving the working application out of the way.
    if ! INSTALL_STAGE="$(mktemp -d "/Applications/.filmpeek.XXXXXX")"; then
        echo "No write access to /Applications. Copy $OUTPUT to ~/Applications instead." >&2
        exit 1
    fi
    if ! ditto "$OUTPUT" "$INSTALL_STAGE/new.app" || ! codesign --verify --deep --strict "$INSTALL_STAGE/new.app"; then
        rm -rf "$INSTALL_STAGE"
        exit 1
    fi
    INSTALL_BACKUP="$(mktemp -d "$ROOT_DIR/work/install-backup.XXXXXX")"
    if [ -d "$INSTALL" ]; then
        mv "$INSTALL" "$INSTALL_BACKUP/影分快查.app"
        echo "Previous app saved in $INSTALL_BACKUP"
    fi
    if ! mv "$INSTALL_STAGE/new.app" "$INSTALL" || ! codesign --verify --deep --strict "$INSTALL"; then
        if [ -d "$INSTALL" ]; then mv "$INSTALL" "$INSTALL_STAGE/failed.app"; fi
        if [ -d "$INSTALL_BACKUP/影分快查.app" ]; then mv "$INSTALL_BACKUP/影分快查.app" "$INSTALL"; fi
        rm -rf "$INSTALL_STAGE"
        exit 1
    fi
    rmdir "$INSTALL_STAGE"
    RUN_BUNDLE="$INSTALL"
fi
echo "$RUN_BUNDLE"
case "$MODE" in
  --build-only) exit 0 ;;
  --debug|debug) lldb -- "$OUTPUT/Contents/MacOS/FilmPeek" ;;
  --logs|logs) open -n "$RUN_BUNDLE"; /usr/bin/log stream --info --style compact --predicate 'process == "FilmPeek"' ;;
  --telemetry|telemetry) open -n "$RUN_BUNDLE"; /usr/bin/log stream --info --style compact --predicate 'subsystem == "com.yaooop.FilmPeek"' ;;
  run|--install) open -n "$RUN_BUNDLE" ;;
  --verify|verify) open -n "$RUN_BUNDLE"; sleep 1; pgrep -u "$(id -u)" -x "$APP_NAME" >/dev/null ;;
esac
