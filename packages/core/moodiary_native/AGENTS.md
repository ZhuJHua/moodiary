# moodiary_native: Pigeon and native bridge conventions

- **Scope boundary**: Window-level Pigeon bridges tied to host windowing or app lifecycle live in `desktop/` (`pigeons/window_events.dart`, `macos/Runner`, `windows/runner`). All other app-level Flutter-to-native calls belong in `moodiary_native` (clipboard, location, reminder notifications and permission, file staging, keyboard height, background keep-alive; `windows/` implements desktop APIs in C++). Never add ad-hoc `MethodChannel`s or native feature code in app runners. `mhaptics` in `foundation` belongs exclusively to `mui`.
- **Darwin sharing**: `sharedDarwinSource: true` shares Swift sources between iOS and macOS.
- **One Pigeon file per feature**: Generate only the platforms a feature targets, all into one Kotlin package and one Swift module.
  - **Error class trap**: Each platform's error class comes from the first file targeting it (Kotlin & Swift: `html_clipboard.dart`); **every later file targeting that platform must set `includeErrorClass: false`**.
  - **Windows C++**: Use `moodiary_native::<feature>` namespaces per feature.
- **Proof**: Run `fvm dart tool/task.dart pigeon` after editing any `pigeons/*.dart` file and commit generated outputs.
