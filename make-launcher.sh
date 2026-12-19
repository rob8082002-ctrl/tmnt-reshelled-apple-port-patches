#!/bin/bash
set -euo pipefail

root=$(cd "$(dirname "$0")" && pwd)
output="${1:-$root/TMNT Re-Shelled Launcher.app}"
case "$output" in *.app) ;; *) echo "Choose a destination ending in .app." >&2; exit 64;; esac
parent=$(cd "$(dirname "$output")" && pwd -P)
output="$parent/$(basename "$output")"
[[ ! -e "$output" && ! -L "$output" ]] || { echo "Output already exists: $output" >&2; exit 73; }
work=$(mktemp -d "$parent/.tmnt-launcher-stage.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
app="$work/$(basename "$output")"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
export CLANG_MODULE_CACHE_PATH="$work/module-cache"
xcrun swiftc -swift-version 5 -target arm64-apple-macosx14.0 -parse-as-library -O \
    "$root/Launcher.swift" -o "$app/Contents/MacOS/TMNTReShelledLauncher"
cp "$root/LauncherInfo.plist" "$app/Contents/Info.plist"
for file in build-macos.sh apple-port.patch rexglue-apple.patch sdl-uikit.patch LICENSE LICENSE-ReXGlue LICENSE-SDL; do
    cp "$root/$file" "$app/Contents/Resources/"
done
codesign --force --sign - "$app"
codesign --verify --strict "$app"
mv -n "$app" "$output"
[[ ! -e "$app" ]] || { echo "Output appeared during build: $output" >&2; exit 73; }
echo "$output"
