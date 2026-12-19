# TMNT Re-Shelled Apple port patches

Source preview for the Apple Silicon macOS and iOS ports of the Xbox 360 recompile. This repository contains the Apple changes, documentation and upstream license. Supply your own extracted Xbox 360 game and build dependencies locally. Game data, generated translations, artwork, saves, credentials and compiled apps are excluded.

## Build

Follow [the pinned build instructions](BUILD.md) for macOS arm64 or iOS arm64. The preview includes the game port patch, the matching ReXGlue SDK patch, and the SDL UIKit fix.

## Verification and limits

A clean checkout of upstream v0.2.0 accepted the public game patch. Both local XEX hashes matched and ReXGlue regenerated the game and module. The macOS executable and module linked as ARM64 against the freshly built patched RelWithDebInfo SDK. The Vulkan vertex parity test passed. A 12-second isolated launch validated the game files and rendered frames through MoltenVK. The primitive-restart warning still appeared. Title screen and Stage 1 were outside this smoke check.

The same clean game checkout built an unsigned iOS ARM64 device app with the TMNT_r module and one shared SDL3 framework. This check ended at build and bundle inspection. Earlier gameplay testing on an iPhone 15 Pro Max worked. The tester attributed the heat to that device’s thermal behavior. On mobile builds that expose the settings, use a 30 FPS cap and 1× render scale to reduce the workload.

## Credits

Robert McNiel coordinated the Apple port and device testing. OpenAI Codex contributed Apple platform integration, rendering fixes, build tooling, and packaging. Saulob and the upstream contributors maintain the Xbox 360 recompile. Upstream components retain their original credits and licenses.

## Support

[Support Robert McNiel’s porting work on Venmo](https://www.venmo.com/u/Rob808_2002).
