---
name: moodiary-native
description: Change Moodiary native code or its build, covering Rust fast_* crates, flutter_rust_bridge, Pigeon APIs, build hooks, third-party licenses, iOS privacy manifests and the Windows toolchain.
---

# Moodiary native code

## Pigeon

- App-level Flutter-to-native calls are Pigeon APIs in `moodiary_native`, not MethodChannels or code in the app runners. Only bridges tied to the window or app lifecycle live in `desktop/`. `mhaptics` is for `mui` alone.
- Use one pigeon file per feature and generate only the platforms it needs. Kotlin and Swift outputs share one package and module, so only the first file for a platform (`html_clipboard.dart`) defines the error class; the others set `includeErrorClass: false`. Windows C++ uses `moodiary_native::<feature>` namespaces.
- iOS and macOS share Swift sources through `sharedDarwinSource: true`.
- After editing, run `fvm dart tool/task.dart pigeon`.

## Rust

Each `fast_*` package ships its own crate, library, hook, toolchain file and lockfile. Split freely, but never duplicate a dependency stack: HTTP, sync and LLM share the network base in `fast_core`.

| Package | Used by | Loaded |
|---|---|---|
| fast_core | one owner per facade (`_rustFacadeOwners`) | lazily |
| fast_image | everywhere | at startup |
| fast_press | moodiary_export | on first export |
| fast_zip | moodiary_export, moodiary_sync | on first archive or extract |
| fast_crypto | everywhere | on each call |
| fast_llama | moodiary_local_ai | on first model load (macOS) or hardware probe (Windows) |

- After touching `rust/src/api`, run `fvm dart tool/task.dart gen-rust`.
- Initialize a runtime before constructing its opaque handles, such as `CancelToken`. Handles cannot cross native libraries.
- There is no `[workspace.dependencies]`: pin the same crate to the same version in every package.

## Hooks, licenses and privacy

- Rust and license hooks also run for tests and desktop builds. To skip them in tests, set `hooks.user_defines.<pkg>.build_assets: false` or `hooks.user_defines.<app>.licenses: false` in the root pubspec, and do not commit that.
- Tests need `sqlite3_vec` and `sqlite3_simple` built for the host. The root pubspec dev-depends on `moodiary_data`, `sqlite3_vec` and `mui` because hooks and test assets only build for the current package's dependencies.
- The license manifest needs `cargo install cargo-about --version 0.9.2 --locked --features cli`.
- A new iOS native framework needs a required-reason check and an entry in `mobile/ios/scripts/embed_framework_privacy_manifests.sh`. `fast*` frameworks are covered automatically.

## Windows

- Install Visual Studio C++ Build Tools with ATL, the Windows SDK, the Vulkan SDK, CMake, Ninja, Python 3 and NASM, and set `git config --global core.longpaths true` and `git config --global core.symlinks true`. Put the Vulkan SDK's `Bin` on `PATH`: build hooks never see `VULKAN_SDK`.
- `fast_llama` builds in `%USERPROFILE%\.fl` to stay under MAX_PATH. Set `CARGO_TARGET_DIR` to it when running cargo on that crate directly.
- The AUMID `cn.yooss.moodiary` must match in `windows/runner/main.cpp`, `windows/installer/moodiary.iss` and `moodiary_native`'s `win_utils.h`. The single-instance mutex must match in `main.cpp` and `windows/installer/ui.iss`.
