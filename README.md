# TMNT Re-Shelled Apple port patches

Source preview for the Apple Silicon macOS and iOS ports of the Xbox 360 recompile. This repository contains the Apple changes, documentation and upstream license. Supply your own extracted Xbox 360 game and build dependencies locally. Game data, generated translations, artwork, saves, credentials and compiled apps are excluded.

## Mac launcher

On an Apple Silicon Mac running macOS 14 or later, install full Xcode and CMake and Ninja. With Homebrew, run `brew install cmake ninja`. From this source checkout, build the launcher locally:

```sh
bash make-launcher.sh
open "TMNT Re-Shelled Launcher.app"
```

1. **Import** your extracted Xbox 360 game folder containing `default.xex`, `TMNT_r.xex`, and the other game files. The launcher checks both executable hashes against the supported revision.
2. **Build** in a parent folder with several gigabytes free. The launcher creates a new workspace, fetches the pinned public sources, applies the Apple patches, and builds ReXGlue, MoltenVK, the game, and its module. Use **Open Log** to follow progress.
3. **Play** from the launcher. Keep the imported game folder and the build workspace available. The game reads assets from the selected folder, and the workspace holds the local profile and saves.

The launcher is built on your Mac. The source archives contain no game data or compiled apps. The [manual macOS and iOS steps](BUILD.md) remain available.

## Build

Follow [the pinned build instructions](BUILD.md) for macOS arm64 or iOS arm64. The preview includes the game port patch, the matching ReXGlue SDK patch, and the SDL UIKit fix.

## Verification and limits

A clean checkout of upstream v0.2.0 accepted the public game patch. Both local XEX hashes matched and ReXGlue regenerated the game and module. The macOS executable and module linked as ARM64 against the freshly built patched RelWithDebInfo SDK. The Vulkan vertex parity test passed. A 12-second isolated launch validated the game files and rendered frames through MoltenVK. The primitive-restart warning still appeared. Title screen and Stage 1 were outside this smoke check.

The same clean game checkout built an unsigned iOS ARM64 device app with the TMNT_r module and one shared SDL3 framework. This check ended at build and bundle inspection. Earlier gameplay testing on an iPhone 15 Pro Max worked. The tester attributed the heat to that device’s thermal behavior. On mobile builds that expose the settings, use a 30 FPS cap and 1× render scale to reduce the workload.

## Credits

Robert McNiel coordinated the Apple port and device testing. OpenAI Codex contributed Apple platform integration, rendering fixes, build tooling, and packaging. Saulob and the upstream contributors maintain the Xbox 360 recompile. Upstream components retain their original credits and licenses.

## Support

[Support Robert McNiel’s porting work on Venmo](https://www.venmo.com/u/Rob808_2002).
