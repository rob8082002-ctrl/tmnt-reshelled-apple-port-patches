#!/bin/bash
set -euo pipefail

root=$(cd "$(dirname "$0")" && pwd)
mode="${1:-}"
case "$mode:$#" in
    validate:2|build:3|play:3) ;;
    *) echo "Usage: $0 validate GAME_FOLDER | {build|play} GAME_FOLDER WORKSPACE" >&2; exit 64 ;;
esac
[[ "$(uname -s)" == Darwin && "$(uname -m)" == arm64 ]] || { echo "Apple Silicon macOS required." >&2; exit 69; }
data=$(cd "$2" && pwd -P)

check_xex() {
    local path="$data/$1" actual
    [[ -f "$path" && "$(stat -f %z "$path")" == "$2" ]] || {
        echo "Missing or incorrect-size executable: $1. Select the supported extracted game folder." >&2
        exit 65
    }
    actual=$(shasum -a 256 "$path")
    [[ "${actual%% *}" == "$3" ]] || { echo "Unsupported Xbox 360 executable revision: $1." >&2; exit 65; }
}
check_xex default.xex 4808704 5ff5b37e120b1f2c3057d78bfc8c8ad6885c3fa576aecb3026e23e6044c5c3de
check_xex TMNT_r.xex 2002944 c6c19bd1d3de0c0af3651de201e8cac47d9c380c03060734f6f649e83ee89dd9
if [[ "$mode" == validate ]]; then
    echo "Both Xbox 360 executables match the supported revision."
    exit 0
fi

parent=$(cd "$(dirname "$3")" && pwd -P)
work="$parent/$(basename "$3")"
sdk="$work/mac-sdk"
out="$work/macos"
exe="$out/tmnt_turtles_in_time_reshelled"

if [[ "$mode" == play ]]; then
    [[ -f "$work/build-complete" && -x "$exe" ]] || { echo "Build this workspace before playing." >&2; exit 66; }
    mkdir -p "$work/profile"
    cd "$out"
    export DYLD_LIBRARY_PATH="$sdk/lib"
    export VK_DRIVER_FILES="$sdk/share/vulkan/icd.d/MoltenVK_icd.json"
    exec "$exe" --tmnt_skip_launcher=true --game_data_root="$data" --user_data_root="$work/profile"
fi

case "$work/" in
    "$data/"*) echo "Choose a workspace outside the imported game folder." >&2; exit 64 ;;
esac
for tool in git cmake ninja clang codesign; do
    command -v "$tool" >/dev/null || { echo "Missing build tool: $tool. Check the README." >&2; exit 69; }
done
xcrun --sdk macosx --show-sdk-path >/dev/null
mkdir "$work"
mkdir "$work/tmp"
export TMPDIR="$work/tmp"
export CLANG_MODULE_CACHE_PATH="$work/tmp/module-cache"

checkout() {
    git init -q "$1"
    git -C "$1" fetch --quiet --depth 1 "$2" "$3"
    git -C "$1" checkout --quiet --detach FETCH_HEAD
    [[ "$(git -C "$1" rev-parse HEAD)" == "$3" ]]
    git -C "$1" submodule update --init --recursive --jobs 4
}

game="$work/tmnt"
rex="$work/rexglue"
echo "Fetching pinned TMNT and ReXGlue source."
checkout "$game" https://github.com/saulob/tmnt-turtles-in-time-reshelled-recompiled.git 337eefc0d4a15111f7bfea3e322d1f744410809e
checkout "$rex" https://github.com/rexglue/rexglue-sdk.git f5337cdc947ff6d4c4196737e2c807a48f2a1fc2
git -C "$game" apply "$root/apple-port.patch"
git -C "$rex" apply "$root/rexglue-apple.patch"
git -C "$rex/thirdparty/sdl3" apply "$root/sdl-uikit.patch"

echo "Building the ARM64 SDK and MoltenVK."
cmake -S "$rex" -B "$work/sdk-build" -G Ninja \
    -DCMAKE_BUILD_TYPE=RelWithDebInfo -DCMAKE_OSX_ARCHITECTURES=arm64 \
    -DREXGLUE_USE_VULKAN=ON -DREXGLUE_ENABLE_FIDELITYFX=OFF \
    -DREXGLUE_BUILD_TESTS=OFF -DCMAKE_INSTALL_PREFIX="$sdk"
cmake --build "$work/sdk-build" --parallel 6
HOME="$work/tmp" cmake --install "$work/sdk-build"
ln -s rexgluerd "$sdk/bin/rexglue"
codesign --force --sign - "$sdk/bin/rexgluerd"
(cd "$sdk" && shasum -a 256 lib/librexruntimerd.dylib lib/librexgpu-xenosrd.dylib \
    > rexruntime-patch-macos-RelWithDebInfo.sha256)

echo "Generating and compiling the game and TMNT_r module."
mkdir -p "$game/game"
ln -s "$data" "$game/game/extracted"
(cd "$game" && bash tools/codegen-macos.sh "$sdk/bin/rexglue")
cmake -S "$game" -B "$out" -G Ninja \
    -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_BUILD_TYPE=RelWithDebInfo \
    -DTMNT_SDK_DIR="$sdk" -Drexglue_DIR="$sdk/lib/cmake/rexglue"
cmake --build "$out" --target tmnt_turtles_in_time_reshelled tmnt_rexglue_staging --parallel 6
lipo -verify_arch arm64 "$exe"
lipo -verify_arch arm64 "$out/libtmnt_turtles_in_time_reshelled_TMNT_r.dylib"
touch "$work/build-complete"
echo "Build complete."
