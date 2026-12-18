# Build TMNT Re-Shelled for Apple platforms

Use an Apple Silicon Mac with full Xcode selected, CMake and Ninja. Put this workspace on a volume with room for the SDK, Xcode intermediates and generated C++. Keep game files and build outputs local. The commands assume Bash or Zsh and start in the root of this preview checkout.

## Pin and patch the two checkouts

```sh
PREVIEW="$PWD"
WORK="/absolute/path/to/a/new/build-workspace"
mkdir -p "$WORK"
git clone https://github.com/saulob/tmnt-turtles-in-time-reshelled-recompiled.git "$WORK/tmnt"
git -C "$WORK/tmnt" checkout --detach 337eefc0d4a15111f7bfea3e322d1f744410809e
git -C "$WORK/tmnt" submodule update --init --recursive
git -C "$WORK/tmnt" apply --check "$PREVIEW/apple-port.patch"
git -C "$WORK/tmnt" apply "$PREVIEW/apple-port.patch"

git clone https://github.com/rexglue/rexglue-sdk.git "$WORK/rexglue"
git -C "$WORK/rexglue" checkout --detach f5337cdc947ff6d4c4196737e2c807a48f2a1fc2
git -C "$WORK/rexglue" submodule update --init --recursive
git -C "$WORK/rexglue" apply --check "$PREVIEW/rexglue-apple.patch"
git -C "$WORK/rexglue" apply "$PREVIEW/rexglue-apple.patch"
git -C "$WORK/rexglue/thirdparty/sdl3" apply "$PREVIEW/sdl-uikit.patch"
```

The complete SDK patch already incorporates the required upstream TMNT runtime changes and the Apple runtime changes. The individual SDK patches inside the game checkout are useful for reference. Apply the complete SDK patch once.

## Build the host SDK and regenerate the game

Use RelWithDebInfo for the host SDK. The SDK patch makes the optimized code generator, Vulkan loader, and MoltenVK available from that installation.

```sh
MAC_SDK="$WORK/mac-sdk"
cmake -S "$WORK/rexglue" -B "$WORK/sdk-build" -G Ninja \
  -DCMAKE_BUILD_TYPE=RelWithDebInfo -DCMAKE_OSX_ARCHITECTURES=arm64 \
  -DREXGLUE_USE_VULKAN=ON -DREXGLUE_ENABLE_FIDELITYFX=OFF \
  -DREXGLUE_BUILD_TESTS=OFF -DCMAKE_INSTALL_PREFIX="$MAC_SDK"
cmake --build "$WORK/sdk-build" --parallel
cmake --install "$WORK/sdk-build"
ln -s rexgluerd "$MAC_SDK/bin/rexglue"
codesign --force --sign - "$MAC_SDK/bin/rexgluerd"
(cd "$MAC_SDK" && shasum -a 256 lib/librexruntimerd.dylib lib/librexgpu-xenosrd.dylib \
  > rexruntime-patch-macos-RelWithDebInfo.sha256)

GAME="$WORK/tmnt"
GAME_DATA="/absolute/path/to/your/extracted/Xbox-360-game"
mkdir -p "$GAME/game"
ln -s "$GAME_DATA" "$GAME/game/extracted"
(cd "$GAME" && bash tools/codegen-macos.sh "$MAC_SDK/bin/rexglue")
```

The code generator checks the exact supported revisions of `default.xex` and `TMNT_r.xex` before generating sources for both modules. Leave the extracted game directory in place for runtime data.

## macOS arm64

The parity test covers the shader match and repeated vertex-range requests. The smoke command uses an isolated local profile.

```sh
MAC_CONFIG=RelWithDebInfo
cmake -S "$GAME" -B "$WORK/macos" -G Ninja \
  -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_BUILD_TYPE="$MAC_CONFIG" \
  -DTMNT_SDK_DIR="$MAC_SDK"
cmake --build "$WORK/macos" --target tmnt_turtles_in_time_reshelled tmnt_rexglue_staging --parallel
xcrun clang++ -std=c++23 -I"$WORK/rexglue/include" \
  "$GAME/tests/vulkan_vertex_parity_tests.cpp" -o "$WORK/vulkan-vertex-parity"
"$WORK/vulkan-vertex-parity"
mkdir -p "$WORK/test-profile"
(cd "$WORK/macos" && \
  DYLD_LIBRARY_PATH="$MAC_SDK/lib" \
  VK_DRIVER_FILES="$MAC_SDK/share/vulkan/icd.d/MoltenVK_icd.json" \
  ./tmnt_turtles_in_time_reshelled --tmnt_skip_launcher=true \
    --game_data_root="$GAME_DATA" --user_data_root="$WORK/test-profile")
```

## iOS arm64

Use a static MoltenVK 1.4.2 XCFramework with an `ios-arm64` device slice. The Xcode project builds the game, the TMNT_r module and the ReXGlue runtime as device targets. It uses a single shared SDL3 framework for the app and runtime. The iOS deployment target in this recipe is 17.0. Keep the SDK checkout isolated because its CMake targets write to its own platform-specific output folders.

```sh
MOLTENVK="/absolute/path/to/static/MoltenVK.xcframework"
cmake -S "$GAME" -B "$WORK/ios" -G Xcode \
  -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT=iphoneos \
  -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=17.0 \
  -DTMNT_SDK_DIR="$MAC_SDK" -DREXSDK_DIR="$WORK/rexglue" \
  -DREXGLUE_HOST_CODEGEN="$MAC_SDK/bin/rexglue" \
  -DMOLTENVK_XCFRAMEWORK="$MOLTENVK" -DREXGLUE_BUILD_TESTS=OFF \
  -DSDL_FRAMEWORK=ON -DSDL_SHARED=ON -DSDL_STATIC=OFF
PROJECT="$WORK/ios/tmnt_turtles_in_time_reshelled.xcodeproj"
SCHEME=tmnt_turtles_in_time_reshelled
xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath "$WORK/derived" \
  CODE_SIGNING_ALLOWED=NO build
```

For a local device archive, reconfigure with your own `-DTMNT_IOS_DEVELOPMENT_TEAM` and `-DTMNT_IOS_BUNDLE_IDENTIFIER` values. Use an Apple Development signing identity and a registered iPhone.

```sh
xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath "$WORK/derived" \
  -archivePath "$WORK/TMNT.xcarchive" -allowProvisioningUpdates archive
xcodebuild -exportArchive -archivePath "$WORK/TMNT.xcarchive" \
  -exportOptionsPlist "$GAME/packaging/ios/DevelopmentExport.plist" \
  -exportPath "$WORK/ios-export" -allowProvisioningUpdates
```

Keep the export local. Stage the extracted data in `Documents/game` inside the app’s container, with both XEX files at the top level of that directory.

## Verification scope

The build check used Xcode 27.3 and CMake 4.3.4 on Apple Silicon. The published game patch applied to a fresh upstream checkout, and both local XEX hashes passed before code generation. The patched macOS SDK was built from the pinned SDK sources. The iOS Release build produced an unsigned device app and ARM64 TMNT_r, ReXGlue runtime, Xenos and SDL3 frameworks. The executable and runtime both import the same embedded SDL3 framework. Device installation and the signed archive/export commands were outside this run.
