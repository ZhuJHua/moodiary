---
name: moodiary-native
description: Change Moodiary native code or its build, covering Rust fast_* crates, flutter_rust_bridge, Pigeon APIs, build hooks, third-party licenses, iOS privacy manifests and the Windows toolchain.
---

# Moodiary native code

## Pigeon

Window-level Pigeon bridges tied to host windowing or app lifecycle belong in `desktop/` (`pigeons/window_events.dart`, `macos/Runner`, `windows/runner`). All other app-level Flutter-to-native calls use Pigeon APIs in `moodiary_native` (clipboard, location, reminder notifications and permission, file staging, keyboard height, background keep-alive; `windows/` implements the desktop APIs in C++). Avoid ad-hoc MethodChannels and native feature code in app runners. `sharedDarwinSource: true` shares Swift sources between iOS and macOS. The `mhaptics` plugin in `foundation` belongs exclusively to `mui`. One pigeon file per feature, generating only the platforms it needs, all into one Kotlin package and one Swift module; each platform's error class comes from the first file that targets it (in `moodiary_native`, Kotlin and Swift: `html_clipboard.dart`), and every later file sets `includeErrorClass: false` for that platform, while Windows C++ outputs use `moodiary_native::<feature>` namespaces.

## Rust

Principle: split freely, never duplicate dependencies. http / sync / llm share one network base in `fast_core`; graph lives there too. Each package ships its own crate, native library, hook (via `rust_hook`), about.toml, rust-toolchain and Cargo.lock.

| Package | Owner | Loading |
|---|---|---|
| fast_core | one owner per facade: http.dart -> moodiary_http, sync.dart -> moodiary_sync, llm.dart -> moodiary_assistant, graph.dart -> moodiary_diary (`_rustFacadeOwners`) | lazy |
| fast_image | whole repo | startup, `FastImageRuntime.init` |
| fast_press | moodiary_export (`_nativePkgOwners`) | first export |
| fast_zip | moodiary_export / moodiary_sync (`_nativePkgOwners`) | first archive / extract |
| fast_crypto | whole repo | facade self-initializes per call |
| fast_llama | moodiary_local_ai (`_nativePkgOwners`) | first model load (macOS) / hardware probe (Windows) |

- Flutter tests and desktop builds share a host target, so the Rust and license hooks run by default on the host. The `Dart` job in `quality.yml` opts out for tests with `hooks.user_defines.<pkg>.build_assets: false` for Rust and `hooks.user_defines.<app pub name>.licenses: false` for each app in the workspace root pubspec. **Two third-party code assets are needed by the tests** — `sqlite3_vec` and `sqlite3_simple` build for the host (`diary_fts` cannot even be created without the `simple` tokenizer), which is why the root pubspec dev-depends on `moodiary_data` and `sqlite3_vec`.
- Initialize each native runtime before constructing its opaque handles (`CancelToken`); handles cannot cross native libraries. After touching `rust/src/api` run `fvm dart tool/task.dart gen-rust`.
- Use FRB for the in-repo native libraries.
- New iOS native frameworks need a required-reason check; `mobile/ios/scripts/embed_framework_privacy_manifests.sh` writes manifests from `mobile/ios/PrivacyManifests/` (`fast*` get `rust.xcprivacy` automatically; add any other framework to the script).
- No `[workspace.dependencies]`: the same crate is pinned per package, and `tool/check_generated.dart` fails on drift across Cargo.toml, toolchain channel and FRB / ffigen pins.
- Each app calls `buildLicenseManifest(args)` from `license_hook` in its `hook/build.dart` and bundles `assets/licenses/third_party.json`. Generation requires `cargo-about` 0.9.2. The hook scans the in-repo crates (`fast_llama` for desktop) and merges the root `third_party.json` of `sqlite3_simple`, `flutter_tiptap`, `mui` and, for desktop, `sqlite3_vec`, resolved through the workspace `.dart_tool/package_config.json`.

## Windows

- Prerequisites: Visual Studio C++ Build Tools (with ATL), Windows SDK (C++/WinRT), Vulkan SDK (its `Bin` on `PATH`; build hooks never see `VULKAN_SDK`), CMake, Ninja (`rust_hook` sets `CMAKE_GENERATOR=Ninja`), Python 3 (`ggml-vulkan` Shaderc build), NASM (`turbojpeg-sys` SIMD), and `git config --global core.longpaths true` for cargo's llama.cpp checkout.
- `fast_llama` builds in `%USERPROFILE%\.fl` to stay under MAX_PATH. Set `CARGO_TARGET_DIR` to it when running cargo on that crate directly.
- The AUMID `cn.yooss.moodiary` must match in `windows/runner/main.cpp`, `windows/installer/moodiary.iss` and `moodiary_native`'s `win_utils.h`, and the single-instance mutex in `main.cpp` and `windows/installer/ui.iss`.
- Reminders fire in-process, so only while the app runs.
