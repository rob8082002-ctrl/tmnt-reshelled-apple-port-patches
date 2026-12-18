# TMNT Re-Shelled Apple port patches

Source preview for the Apple Silicon macOS and iOS ports of the Xbox 360 recompile. This repository contains the Apple changes, documentation and upstream license. Supply your own extracted Xbox 360 game and build dependencies locally. Game data, generated translations, artwork, saves, credentials and compiled apps are excluded.

## Apply the patch

Start with [saulob’s upstream recompile](https://github.com/saulob/tmnt-turtles-in-time-reshelled-recompiled) at commit `337eefc0d4a15111f7bfea3e322d1f744410809e` (v0.2.0). From that checkout, run:

```sh
git apply --check /path/to/apple-port.patch
git apply /path/to/apple-port.patch
```

- Use Xcode, CMake and an Apple Silicon Mac. Follow the upstream build instructions for dependency setup.
- Put your extracted game into `game/extracted` locally. Run `tools/codegen-macos.sh /path/to/rexglue/bin/rexglue` with a matching patched ReXGlue 0.10.0 SDK. The script checks both XEX revisions before generation.
- Apply the upstream runtime patches and the relevant Apple SDK source patches from `patches/macos` to your matching ReXGlue source before building the runtime and GPU plugin. Configure the game with `TMNT_SDK_DIR` pointing to that platform's SDK installation. The Apple runtime needs MoltenVK and SDL.
- The macOS executable can use `--tmnt_skip_launcher --game_data_root=/path/to/game/extracted`. For iOS, use an Xcode device build with your local iOS runtime and MoltenVK framework, set `TMNT_IOS_DEVELOPMENT_TEAM` and `TMNT_IOS_BUNDLE_IDENTIFIER`, and supply the game data locally through the app’s Documents directory.

## Verification and limits

The patch was checked against the pinned upstream tree. This preview does not include a complete SDK build recipe or a signed IPA. Earlier local builds ran on Apple Silicon macOS and on an iPhone 15 Pro Max. The iPhone ran hot during gameplay. A fresh end-to-end build from this published patch has not been verified.

## Credits

Robert McNiel coordinated the Apple port and device testing. OpenAI Codex contributed Apple platform integration, rendering fixes, build tooling, and packaging. Saulob and the upstream contributors maintain the Xbox 360 recompile. Upstream components retain their original credits and licenses.
