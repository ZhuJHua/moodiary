# Changelog

All notable changes to this project will be documented in this file.

## [2.10.1] - 2026-12-01

> [!NOTE]
> 从 **2.7.3 及更早版本** 升级的用户请先参考 [v2.10.0 说明](https://github.com/ZhuJHua/moodiary/releases/tag/v2.10.0)，先覆盖安装 2.9.2 完成迁移后再升级。

### 问题修复

- 修复同步控制台页面无法加载当天同步日志，以及在该页面停留时持续重绘导致设备发热的问题 (#438)

---

> [!NOTE]
> Upgrading from **2.7.3 or earlier**? Please see the [v2.10.0 notes](https://github.com/ZhuJHua/moodiary/releases/tag/v2.10.0) and update through 2.9.2 first to migrate your data.

### Bug Fixes

- Fixed the sync console failing to load daily sync logs and causing device heating due to continuous repaints on that screen (#438)

## [2.10.0] - 2026-11-30

> [!WARNING]
> **升级提醒：旧版数据库迁移移除 & 同步升级**
>
> **1. 移除旧版（Isar）数据库迁移（仅影响 Android 2.7.3 及更早版本）** (#421)
> - **2.8.1 及以后版本**不受影响，可直接升级。
> - **2.7.3 及更早版本**请先**覆盖安装 2.9.2** 并打开完成迁移，再升级 2.10.0。
> - **已直接安装 2.10.0** 的用户会看到提示页（旧数据完好保留），可选择放弃旧数据，或按以下方式恢复：
>   1. 导出备份并保存到应用外，卸载心绪日记 2.10.0，保留备份文件。
>   2. 安装 2.7.3，导入刚刚保存的 ZIP 备份。
>   3. 覆盖安装 2.9.2，打开应用并完成数据迁移。
>   4. 覆盖安装 2.10.0。
> - **2.7.3 及更早版本的备份 ZIP 无法直接导入 2.10.0**，需先在 2.7.3 导入后再升级至 2.9.2 完成迁移。
>
> **2. 同步格式升级** (#406)
> - 云端同步（v4）、局域网传输（v5）及本地备份格式已升级。2.10.0 首次同步云端后会自动升级远端格式，**2.9.2 及更早版本将无法再同步或进行局域网传输**，请将所有设备更新至 2.10.0。

### 更新内容

- **编辑器体验优化**：重构编辑器，打开与输入更流畅，取消独立标题栏 (#387, #434, #435)
- **标签功能**：支持添加、筛选、管理标签并跨设备同步 (#406, #408)
- **写日记提醒**：新增本地定时提醒 (#396)
- **AI 助手与 MCP**：新增隐藏助手开关；支持设置日记时间；Android 新增本地 MCP 服务 (#385, #402, #405)
- **更多功能与优化**：新增下拉同步、媒体库查看附件与合并地点，优化首页加载与滑动体验 (#331, #365, #428, #429, #430)

### 问题修复

- 修复 AI 助手编辑日记时可能丢失原有内容，以及工具审批预览中时间与已删分类显示异常的问题 (#401, #436)
- 修复退出或切换日记时末次编辑未能及时保存，以及阅读模式下拖选文本手柄异常的问题 (#436)
- 修复 iOS 端本地 AI 模型（ONNX Runtime）无法下载及定位偶发返回无效缓存的问题 (#418, #436)
- 修复首页分页加载不稳定、部分页面应用锁判断异常及媒体库刷新后音频时长未更新的问题 (#428, #436)

---

> [!WARNING]
> **Important: Legacy Database Migration Removed & Sync Upgrade**
>
> **1. Legacy (Isar) migration removed (Android 2.7.3 and earlier only)** (#421)
> - Users on **2.8.1 or later** are unaffected and can update directly.
> - Users on **2.7.3 or earlier** must first **update to 2.9.2 without uninstalling**, open the app to finish migrating, then update to 2.10.0.
> - If you **already installed 2.10.0 directly**, a notice screen will appear with your old data intact. You can continue without it, or recover it:
>   1. Export and save the backup outside the app, then uninstall Moodiary 2.10.0 while keeping the backup file.
>   2. Install version 2.7.3 and import the backup ZIP.
>   3. Update to 2.9.2 without uninstalling. Open the app and finish the migration.
>   4. Update to 2.10.0 without uninstalling.
> - **Backup ZIPs from 2.7.3 or earlier cannot be imported directly into 2.10.0**; restore in 2.7.3 and upgrade through 2.9.2 first.
>
> **2. Sync format upgrade** (#406)
> - Cloud sync (v4), LAN transfer (v5), and local backup formats have been upgraded. Once 2.10.0 syncs with your cloud remote, **2.9.2 and earlier can no longer sync with it or transfer over LAN**. Please update all devices to 2.10.0.

### What's New

- **Editor improvements**: Rebuilt editor for faster loading and smoother typing, without a separate title field (#387, #434, #435)
- **Tags**: Add, filter, and manage tags with multi-device sync (#406, #408)
- **Writing reminders**: Local scheduled reminders for journaling (#396)
- **AI Assistant & MCP**: Option to hide the assistant, set diary date/time, and local MCP server on Android (#385, #402, #405)
- **More improvements**: Pull-to-sync, attachments in the media library, merge duplicate places, and faster home scrolling (#331, #365, #428, #429, #430)

### Bug Fixes

- Fixed AI assistant edits potentially losing existing diary content, and fixed time/deleted-category display in tool approval previews (#401, #436)
- Fixed final edits sometimes not saving when leaving or switching diaries, and fixed text selection handles in read mode (#436)
- Fixed on-device AI model (ONNX Runtime) downloads on iOS and invalid cached location readings (#418, #436)
- Fixed home pagination instability, app lock detection on certain routes, and stale audio durations after refreshing the media library (#428, #436)

## [2.9.2] - 2026-11-02

### 🚀 Features

- *(settings)* Replace the forum link with the privacy policy (#373)
- *(mui)* Adopt liquid glass for the bottom navigation bar (#375)

### 🐛 Bug Fixes

- *(ios)* Add privacy manifests and specific purpose strings for App Store review (#369)
- *(ios)* Stop passing conflicting profile options to sigh (#370)
- *(ios)* Show the status bar (#374)
- Left-align titles and tidy small UI issues (#376)

### 📚 Documentation

- Add a contributor license agreement (#371)

### ⚙️ Miscellaneous Tasks

- *(ios)* Add fastlane TestFlight and App Store delivery (#367)
- *(ios)* Lower the minimum iOS version to 16.0 (#378)

## [2.9.1] - 2026-10-29

### 🚀 Features

- *(settings)* Add a storage page (#357)
- *(settings)* Configurable Hugging Face endpoint (#360)

### 🐛 Bug Fixes

- *(android)* Align Rust libraries to 16 KB pages (#352)
- *(ml)* Upgrade ONNX Runtime to 1.28 to stop SIGILL on SME-only CPUs (#356)
- *(editor)* Stop the autosave loop and lighten diary saves (#358)

## [2.9.0] - 2026-10-26

### 🚀 Features

- *(about)* Check for updates against GitHub releases (#287)
- *(assistant)* Improve the chat list experience (#291)
- *(search)* Rebuild full-text search on an external-content FTS5 index (#295)
- *(assistant)* Model surface, notes and memory, permission gate (#292)
- *(i18n)* Top-level i18n/ tree and vue-i18n for the editor page (#307)
- *(diary)* Rebuild the calendar around month/year scopes with lunar… (#313)
- *(diary)* Improve the map page (#316)
- *(calendar)* Unify day label rendering — term/festival/lunar priority (#318)
- *(sync)* Reset a forgotten E2E password and gate sensitive actions with a passcode (#324)
- *(android)* Add alpha builds and signing fallback (#336)
- *(editor)* Rebuild and improve the editing experience (#334)
- *(mood)* Five-level moods and mood insights (#341)

### 🐛 Bug Fixes

- *(cliff)* Skip release commits and honour a Changelog: skip footer (#279)
- *(sync)* Degrade when the remote rejects a conditional write (#305)
- *(editor)* Stop injecting meta into the page on every keystroke (#306)
- *(me)* Count journal days from the earliest diary (#317)
- *(media)* Keep HEIC orientation (#328)
- *(picker)* Handle limited photo and video access (#338)
- *(media)* Video playback on some hisilicon chips — force GL textures (#329)
- *(picker)* Preview unselected assets on tap (#342)
- *(diary)* Fade the axis below an unset mood into the next node (#345)
- *(editor)* Keep edits that arrive while an autosave is writing (#347)
- *(ios)* Update Rust to 1.99.1 so native libraries load on iOS 27 (#346)
- *(diary)* Render a diary in one pass once its data is ready (#351)

### 🚜 Refactor

- *(rag)* Move the sqlite-vec binding out into the sqlite3_vec package (#299)
- *(ml)* Drop mood suggestion (#300)

### 📚 Documentation

- Trim derivable content from CLAUDE.md (#333)
- Migrate agent guidance and clean up documentation (#337)

### ⚙️ Miscellaneous Tasks

- Run dart format and regenerate build_runner output (#293)
- Regenerate rust FFI bindings (#294)
- Fix fork PR labelling and switch to native auto-merge (#314)
- Remove the issue-labeled workflow (#323)

## [2.8.1] - 2026-09-07

2.8.1 rebuilds Moodiary on new foundations: a new database, a new editor, a new
design system and on-device AI. Everything below is stated relative to 2.7.3.
Upgrading runs a one-time migration of your existing diaries at startup.

### 🚀 Features

- *(data)* SQLite replaces Isar, with FTS5 full-text search, BM25-ranked
  results and semantic search over your diaries
- *(editor)* A new TipTap editor with image resizing, inline video, audio
  recording, custom fonts, first-line indent, wiki links and in-page link
  history
- *(diary)* Timeline and feed home layouts, categories as a filter, long-press
  multi-select, a calendar under Me > Revisit, and a bidirectional-link
  knowledge graph
- *(diary)* 16 emotion and state values replace the old mood scale
- *(diary)* Manual weather, and locations saved as reusable places
- *(ml)* On-device models — Whisper speech-to-text, mood suggestion, and
  embeddings for local semantic search; you can bring your own model
- *(assistant)* A rebuilt AI assistant — any provider and model, agent presets,
  thinking-effort levels, image input, tool calls with tiered approval, a
  JavaScript sandbox, long-term memory and automatic context compaction
- *(sync)* One-way LAN sync with PIN pairing, a self-hosted server backend,
  end-to-end envelope encryption, local zip backup, and a sync console with
  per-run logs
- *(media)* Originals are kept untouched, with tiered thumbnails, a tiled
  viewer for very large images, and text search over images via OCR
- *(export)* Export to Markdown, Word, PDF and image; import Markdown; share a
  diary as a single-entry export
- *(theme)* Grayscale, system-wallpaper and custom colour modes, with font
  scale following the system
- *(ui)* A new design system throughout — unified dialogs, sheets, menus and a
  frosted-glass bottom bar, a new video player, and the Android predictive
  back gesture
- *(security)* The app-lock PIN and API keys move into secure storage, with the
  PIN stored as an Argon2id hash

### ⚡ Performance

- Faster search and indexing, faster diary loading, and smoother scrolling
  through long diaries
- Faster app startup
- Faster media import, export and archiving

### ◀️ Removed

- *(scan)* QR code scanning
- *(sync)* Local JSON import and export
- *(theme)* The in-app font size setting; font scale now follows the system

## [2.7.3] - 2025-03-02

### 🚀 Features

- *(telegram-bot)* Enhance release notification workflow
- *(telegram-bot)* Enhance release notification workflow
- *(llama)* Add LlamaUtil class and update dependencies
- *(text)* Introduce AdaptiveText and EllipsisText components for improved text handling
- *(about)* Replace Text with AnimatedText for dynamic app info display
- *(cache)* Implement LRUCache and AsyncLRUCache for efficient data management
- *(font)* Streamline font loading
- *(font)* Add caching for font name and weight axis retrieval
- *(diary)* Enhance text handling by trimming titles and removing line breaks from content
- *(font)* Enhance font loading capabilities
- *(font)* Clear cache when font style change
- *(aes)* Add aes-gcm encryption algorithm
- Add secure storage to store user key
- Use the new route transition
- Optimize image preview
- Enhance image viewing experience with hero transitions and loading states
- Improve image handling with enhanced hero transitions and dynamic sizing
- Add WindowsBar and MoveTitle widgets for improved window management
- Enhance UI and improve desktop experience (#179)
- Add workflow_run trigger for Git Cliff completion
- Update changelog workflow to check PR merge status before generating changelog
- Add an abstract sync interface
- Enhance diary card views with icons and improve page transitions

### 🐛 Bug Fixes

- *(font)* Fix adding the font may cause the application crash
- *(font)* Fix font is not loaded when startup
- *(log)* Log did not work in release mode
- Route error
- Update application name and improve debug configuration
- Update localization configuration to include synthetic package option
- Update dependencies and remove unused localization imports
- Ci (#177)
- Correct syntax for workflow_run trigger in auto-merge.yml
- Update diary_view to use Get.put for DiaryLogic instantiation

### 💼 Other

- *(*)* Upgrade dependencies

### 🚜 Refactor

- Rename rust library from rust_lib_mood_diary to moodiary_rust
- Remove video page routing and update video state initialization
- Streamline theme management and dynamic color support
- Remove Objectbox plugin references and update tile caching implementation

### ⚙️ Miscellaneous Tasks

- *(*)* Update telegram bot workflow
- *(*)* Adjust the output format of outdated dependencies in the Telegram bot workflow
- *(*)* Adjust the output format of outdated dependencies in the Telegram bot workflow
- *(*)* Adjust the output format of outdated dependencies in the Telegram bot workflow
- *(*)* Adjust the output format of outdated dependencies in the Telegram bot workflow
- *(*)* Adjust the output format of outdated dependencies in the Telegram bot workflow
- *(*)* Adjust the output format of outdated dependencies in the Telegram bot workflow
- *(*)* Adjust the output format of outdated dependencies in the Telegram bot workflow
- *(*)* Adjust the output format of outdated dependencies in the Telegram bot workflow
- Update flutter_rust_bridge to version 2.7.1 and adjust generated files
- Update imports and refresh package version to 3.0.0
- Update readme
- *(*)* Upgrade flutter and frb version
- *(*)* Upgrade flutter version to 3.29.0
- Add git-cliff to generate changelog
- Add git-cliff to generate changelog
- Add git-cliff to generate changelog
- Add git-cliff to generate changelog
- Add git-cliff to generate changelog
- Upgrade actions/checkout to v4 across workflow files
- Fix cliff ci
- Update dependencies in pubspec.yaml to latest versions
- Update NDK and plugin versions in build configuration
- Update .gitignore
- *(fix build error)* [skip ci]

## [2.7.2] - 2025-01-27

### 🚀 Features

- *(ui)* Adjust lock page and correct localization
- *(markdown)* Add support for markdown diary
- *(android)* Update NDK and Kotlin versions
- *(dependencies)* Update SDK and package versions
- *(readme)* Update Flutter and Dart version requirements
- *(category)* Init support nested multi-level classification
- *(*)* Add workflow to send release notifications to Telegram
- *(ui)* Optimize home page ui
- *(ui)* Optimize UI details
- *(about)* Add easter eggs
- *(media)* Optimize UI layout
- *(markdown)* Add markdown preview support
- *(lint)* Add more lint rules
- *(about)* Enhance confetti effect and update duration
- *(text)* Optimize ellipsis text rendering
- *(ui)* Refine window buttons and UI components
- *(ui)* Add simple window button support for windows
- *(msix)* Add msix configuration for store publishing
- *(msix)* Update msix configuration for store
- *(msix)* Update msix config for store publishing
- *(pubspec)* Add logo path for desktop
- *(ui)* Enhance diary card text visibility and format
- *(markdown)* Support markdown editing and embed rendering
- *(home)* Add shadow option for the HomeFab component
- *(ui)* Enhance image viewing and navigation

### 🐛 Bug Fixes

- *(ui)* Improve desktop page switching performance
- *(ui)* Add microsoft yahei ui as default font at windows
- *(*)* Remove pull to refresh at desktop platform

### 💼 Other

- *(macos)* Update code signing and provisioning settings

### 🚜 Refactor

- *(*)* Organize the project structure and use absolute paths uniformly
- *(*)* Optimize project structure
- *(media)* Reconstruct the media library, with more animation and better performance

### 🎨 Styling

- Code clean

### ⚙️ Miscellaneous Tasks

- *(flutter)* Update flutter version to 3.27.2
- Simplify telegram release notification
- *(ci)* Enhance telegram notification with release details
- Refine release notification workflow
- Update Flutter version to 3.27.3
- Update shared_preferences_android to 2.4.3
- *(*)* Adjust msix_config settings in pubspec.yaml
- *(*)* Bump version to 2.7.2+72

## [2.7.1] - 2025-01-18

### 🚀 Features

- *(l10n)* Add full localization support
- *(edit)* Add audio file selection
- *(l10n)* Add localization for diary operations and data sync

### 🐛 Bug Fixes

- *(ci)* Add release drafter
- *(*)* Fix ci
- *(*)* Fix ci
- *(*)* Fix ci
- *(ci)* Fix ci (#107)
- *(*)* Fix ci
- *(*)* Fix ci
- *(calendar)* Filter visible diaries

### 💼 Other

- *(action)* Fix workflow
- *(android)* Upgrade AGP to 8.8.0
- *(android)* Upgrade AGP to 8.8.0

### ⚙️ Miscellaneous Tasks

- *(*)* Update readme
- *(*)* Optimize release note generation logic
- *(*)* Add flutter analyze workflow and dynamic flutter version support
- *(ci)* Adjust flutter analyze trigger
- *(ci)* Install dependencies for rust builder project in flutter analyze workflow
- *(workflow)* Update flutter analyze workflow
- *(ci)* Add dependency installation step for rust builder
- *(*)* Bump version to 2.7.1+71

## [2.7.0] - 2025-01-17

### 🚀 Features

- *(diary)* Init support for multi diary
- *(private)* Add private mode
- *(feedback)* Add new feedback
- *(lock)* Automatically invoke biometrics on startup
- *(edit)* Add multi image picker support
- *(webdav)* Added more option for webdav

### 🐛 Bug Fixes

- *(webdav)* Fix webdav error
- *(logger)* Fix logger can't export
- *(log)* Fix logger
- *(ci)* Fix workflow error (#105)
- *(ci)* Fix ci (#106)
- *(ci)* Fix work flows
- *(media_view)* Fix file time sorting bug in media library
- *(sync)* Fix local sync exception
- *(*)* Fix unexpected issue causing immediate lockup

### 💼 Other

- *(pub)* Update dependencies
- *(pub)* Upgrade dependencies
- *(pub)* Upgrade dependencies
- *(pub)* Upgrade dependencies

### 🚜 Refactor

- *(ui)* Improve ui
- *(ui)* Improve ui
- *(*)* Use refreshed to replace getx &use in app webview
- *(ui)* Improve ui
- *(ui)* Improve ui
- *(ui)* Limit the maximum height of media files in rich text to 300

### 🎨 Styling

- *(*)* Code clean up
- *(*)* Code clean
- *(*)* Code clean

### ⚙️ Miscellaneous Tasks

- *(*)* Update readme
- *(*)* Update readme
- *(*)* Update readme
- *(*)* Update readme
- *(*)* Release at 2.7.0

## [2.6.5] - 2025-01-02

### 🚀 Features

- *(category)* Init support nested multi-level classification
- *(font)* Add support for custom font
- *(ui)* Optimize image and video viewing
- *(ui)* Optimize desktop operating experience
- *(fvm)* Add fvm to manager flutter version
- *(*)* Improve category manager
- *(hitokoto)* Add hitokoto in title
- *(ui)* Add marquee to fix long text
- *(*)* Add dev mode

### 🐛 Bug Fixes

- *(fix display error when local send)* Closes #80
- *(android)* Fix release build error on android platform
- *(logger)* Fix can't catch error log at release mode
- *(webdav)* Fix webdav error when creating dir
- *(ui)* Fix text painter did not match custom text scale
- *(font)* Fix variable font misans vf
- *(action)* Fix github action

### 🚜 Refactor

- *(*)* Add some notice when catching error
- *(ui)* New bottom sheet ui & new theme color picker
- *(home)* New ui for home page
- *(ui)* Add animated switcher to fade
- *(ui)* Remove useless widget & add try catch for hitokoto

### 🎨 Styling

- *(code)* Cleanup the code
- *(*)* Code cleanup

### ⚙️ Miscellaneous Tasks

- *(*)* Update readme
- *(*)* Update readme
- *(*)* Fix isar build error
- *(*)* Release at 2.6.5

## [2.6.4] - 2024-12-15

### 🐛 Bug Fixes

- *(data)* Fix date merge error
- *(data)* Fix data merge error to 2.6.3
- *(diary)* Home page did not remove deleted diary

### 🚜 Refactor

- *(ui)* Improve ui

### ⚙️ Miscellaneous Tasks

- *(*)* Release at 2.6.4 as hotfix

## [2.6.3] - 2024-12-15

### 🚀 Features

- *(icon)* Add new icon for desktop
- *(webdav)* Improve webdav behavior
- *(*)* Add try catch
- *(sync)* Add local sync at home page
- *(webdav)* Improve webdav util
- *(save_image)* Add save image to local
- *(media)* Improve media library
- *(media)* Improve media

### 🐛 Bug Fixes

- *(layout)* Fix home page layout overflow
- *(desktop)* Improve desktop experience
- *(layout)* Fix layout
- *(logic)* Fix did not jump to new category tabview when add category
- *(webdav)* Local did not delete
- *(android)* Fix splash screen not full
- *(lab)* Key did not update after input
- *(log)* Error log did not write into file
- *(local_sync)* Category sync error
- *(location)* Fix can't get location on macos
- *(toast)* Remove flutter hook

### 🚜 Refactor

- *(*)* Remove hitokoto
- *(calendar)* Better calendar view
- *(l10n)* Refactor localization
- *(ui)* Refactor ui
- *(ui)* Refactor rich text adding media
- *(ui)* Make record_sheet_view higher

### ⚡ Performance

- *(image)* Improve image performance
- *(*)* Improve performance
- *(*)* Use isolate to improve performance

### 🎨 Styling

- *(*)* Code clean

### ⚙️ Miscellaneous Tasks

- *(*)* Hotfix at 2.6.1
- *(*)* Update readme
- *(isar)* Gen code
- *(*)* Release at 2.6.3

## [2.6.1] - 2024-12-11

### 🐛 Bug Fixes

- *(data)* Fix data merge error
- *(webdav)* Behavior when has no options
- *(rust)* Frb version
- *(*)* Can't start on some devices

### 🚜 Refactor

- *(*)* Remove font setting
- *(diary_detail)* Remove squad

## [2.6.0] - 2024-12-10

### 🚀 Features

- *(server)* Init server support
- *(kmp)* Add kmp search use rust
- *(webdav)* Init webdav util
- *(server)* Init server
- *(*)* Add rich text and media editor
- *(util)* Add keyboard listener
- *(icon)* Use new app icon
- *(webdav)* Support webdav sync
- *(webdav)* Improve webdav support
- *(edit)* Add auto select category
- *(*)* Add data merge to 2.6.0

### 🐛 Bug Fixes

- *(rust)* Fix string error in kmp
- *(ui)* Fixed layout issues with three-button navigation mode
- *(image_compress)* Fix can't compress heif image
- *(local_send)* Fix can't find ip at ethernet mode

### 💼 Other

- *(pubspec)* Upgrade dependencies
- *(rust)* Update dependencies
- *(rust)* Generated rust builder
- *(*)* Platform build option
- *(pubsepc)* Remove unused dependencies

### 🚜 Refactor

- *(ui)* Improve ui
- *(ui)* Improve ui
- *(*)* Use the new flutter api to catch error

### ⚡ Performance

- *(*)* Improve perf at home page

### ⚙️ Miscellaneous Tasks

- *(git)* Add attributes
- *(*)* Add workflows
- *(release)* Prepare release version 2.6.0

## [2.4.9] - 2024-11-19

### 🐛 Bug Fixes

- *(password)* Remove password error
- *(windows)* Fix biometric auth error in windows
- *(windows)* Fix get video thumbnail error in windows
- *(home)* Fix pagination error

### 🚜 Refactor

- *(image)* Use rust to compress image
- *(ui)* Add some animation
- *(ui)* Improve layout for better user experience
- *(ui)* Improve layout for better user experience
- *(*)* Add category manager

### 🎨 Styling

- *(*)* Code clean

### ⚙️ Miscellaneous Tasks

- *(*)* Release 2.4.9

## [2.4.8] - 2024-11-12

### 🐛 Bug Fixes

- *(*)* Fix many bugs

## [2.4.8-rc] - 2024-11-12

### 🚀 Features

- *(*)* Initial localization and LAN synchronization
- *(macos)* Prepare for macos support
- *(map)* Add map support for viewing and managing diary entry locations
- *(local_send)* Add local send support
- *(local_send)* More improve about local send
- *(*)* Add more function in home page

### 🐛 Bug Fixes

- *(search)* Add title search support
- *(*)* Fix title bar in macos
- *(local_send)* Fix modifying list in loop
- *(map)* Fix map cache error

### 💼 Other

- *(android)* Remove unused dependencies

### 🚜 Refactor

- *(*)* Improve performance

### 🎨 Styling

- *(*)* Code clean

### ⚙️ Miscellaneous Tasks

- *(*)* Release 2.4.8

## [2.4.7] - 2024-10-27

### 🚀 Features

- *(edit)* Add automatic weather getting
- *(page/map)* Map

### 🐛 Bug Fixes

- *(edit)* Fix tooltip position error
- *(edit)* Fix tooltip position
- *(category)* Fix category not be able to deselect
- *(file_util)* Fix share and data export error on windows

### ⚡ Performance

- *(page/setting)* Improve performance

### 🎨 Styling

- *(*)* Code clean

### ⚙️ Miscellaneous Tasks

- *(*)* Release 2.4.7

## [2.4.6] - 2024-10-18

### 🚀 Features

- *(update)* Add check update in app

### 🐛 Bug Fixes

- *(location)* Fix location error
- *(app)* Fix title display on some devices
- *(file_util)* Fix data import and export

## [2.4.5] - 2024-10-17

### 🚀 Features

- *(video)* Add support for video player

### 🐛 Bug Fixes

- *(*)* Landscape cannot be used on Android tablets
- *(weather)* Weather cannot be obtained due to positioning problems

### 💼 Other

- *(android)* Update gradle version
- *(*)* Update version

### 🚜 Refactor

- *(*)* Refactor directory structure
- *(*)* Refactor for  performance

### ⚙️ Miscellaneous Tasks

- *(*)* Code clean

## [2.4.4] - 2024-10-01

### 🚀 Features

- *(ask_question)* Add SQuAD task in diary
- *(media_view)* Add media view in navigator bar
- *(media_view)* Add image manager

### 💼 Other

- *(android)* Change the minSdk 26
- *(pubspec)* Update dependencies

### 🚜 Refactor

- *(*)* Optimize the color scheme

### ⚡ Performance

- *(setting_view)* Cache the list reduces unnecessary rebuild

### 🎨 Styling

- *(*)* Code clean

### ⚙️ Miscellaneous Tasks

- *(lint)* Add lint rules
- *(lfs)* Add lfs support

## [2.4.3] - 2024-09-23

### 🚀 Features

- *(calendar)* Add timeline view in calendar page
- *(home)* Auto hidden navigation bar
- *(calendar_view)* Add calendar view
- *(About)* Add about page
- *(Calendar)* Add expansion panel in calendar view

### 🐛 Bug Fixes

- *(isar)* Fix error when importing data
- *(home)* Fix scrolling error
- *(record_sheet)* Can not start recording after stop recording
- *(calendar)* Unnecessary build in calendar page
- *(*)* Diary is not change after edit or delete

### 💼 Other

- *(pubspec)* Update dependencies
- *(pubspec)* Update dependencies
- *(pubspec)* Update dependencies

### 🚜 Refactor

- *(wave_form)* Make wave form componentized
- *(*)* Make the code clear
- *(*)* Extract the border radius settings
- *(isar)* Add equal method in diary
- *(isar)* Rename the method
- *(pref)* Change the default color when start up
- *(*)* Remove useless method

### ⚙️ Miscellaneous Tasks

- *(theme)* New theme color
- *(*)* Code clean
- *(intl)* More localization
- *(intl)* More localization

## [2.4.2] - 2024-09-19

### 🚀 Features

- *(windows)* Prepare for windows platform
- *(assistant)* Prepare for assistant page

### 🐛 Bug Fixes

- *(diary_details)* Fix banner height
- *(home)* Fix multi scroll in home page
- *(permission_util)* Fix get location on android platform
- *(diary_card)* Fix  an unexpected jump after modify a diary

### 💼 Other

- *(pubspec)* Update dependencies
- *(android)* Remove unused abiFilters
- *(pubspec)* Update dependencies
- *(*)* Remove unused dependencies
- *(pubsepc)* Update dependencies
- *(android)* Update agp version

### 🚜 Refactor

- *(*)* There are so many changes, I don't know what changes, so fuck it

### ⚡ Performance

- *(*)* Improve performance in some cases

### ⚙️ Miscellaneous Tasks

- *(intl)* More localization

## [2.4.1] - 2024-08-26

### 🐛 Bug Fixes

- *(record_sheet)* Fix wave form width anomalies
- *(notice_util)* Something wrong when catching bugs

### 💼 Other

- *(pubspec)* Update dependencies

### ⚡ Performance

- *(home)* Improve performance in home view

<!-- generated by git-cliff -->
