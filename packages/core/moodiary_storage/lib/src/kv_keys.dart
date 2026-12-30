import 'package:moodiary_storage/moodiary_storage.dart';

enum MoodiaryKVs<T extends Object> {
  appVersion<String>(),
  windowLeft<double>(),
  windowTop<double>(),
  windowWidth<double>(),
  windowHeight<double>(),
  windowMaximized<bool>(defaultValue: false),
  desktopListWidth<double>(defaultValue: 300),
  desktopMetadataWidth<double>(defaultValue: 260),
  desktopSidebarCollapsed<bool>(defaultValue: false),
  desktopMetadataVisible<bool>(defaultValue: true),
  desktopMediaDetails<bool>(defaultValue: true),
  desktopMediaGrid<int>(defaultValue: 1),
  desktopLockMinutes<int>(defaultValue: 5),
  desktopLockOnSleep<bool>(defaultValue: true),
  desktopCloseToTray<bool>(defaultValue: false),

  cameraPending<bool>(defaultValue: false),
  firstStart<bool>(defaultValue: true),

  searchIndexBackfilled<bool>(defaultValue: false),

  dbEngineMigrated<bool>(defaultValue: false),
  legacyAbandonJournal<String>(),

  contentSchemaV2<bool>(defaultValue: false),

  autoSync<bool>(defaultValue: false),

  mcpEnabled<bool>(defaultValue: false),

  reminders<String>(defaultValue: '[]'),
  reminderEnabled<bool>(defaultValue: false),
  reminderTapAction<String>(defaultValue: 'openApp'),

  mcpPort<int>(defaultValue: 8765),

  mcpAllowLan<bool>(defaultValue: false),

  syncPollInterval<int>(defaultValue: 30),

  syncProvider<String>(defaultValue: 'webdav'),

  syncConcurrency<int>(defaultValue: 8),

  lastSyncTime<int>(defaultValue: 0),

  syncManifestStat<String>(defaultValue: ''),

  syncPendingLocal<bool>(defaultValue: true),

  syncMigrated<bool>(defaultValue: false),
  syncKeyfileCache<String>(defaultValue: ''),

  syncKeyfilePendingBackends<List<String>>(),

  syncForceMediaReuploadBackends<List<String>>(),

  syncDeviceId<String>(defaultValue: ''),

  lanSendTarget<String>(defaultValue: ''),

  themeAccent<String>(defaultValue: 'gray'),

  moodPalette<String>(defaultValue: 'classic'),

  pendingMoodNotice<bool>(defaultValue: false),

  themeMode<int>(defaultValue: 0),

  hapticsEnabled<bool>(defaultValue: true),

  fontTheme<int>(defaultValue: 0),

  customFont<String>(defaultValue: ''),

  homeViewMode<int>(defaultValue: 3 /* ViewModeType.timeline.number */),
  homeSortMode<int>(defaultValue: 0 /* DiarySort.timeDesc.number */),

  categoryOrder<List<String>>(),

  exportSettings<String>(defaultValue: ''),

  searchHistory<List<String>>(),
  showSemanticResults<bool>(defaultValue: true),
  firstLineIndent<bool>(defaultValue: false),
  showWritingTime<bool>(defaultValue: true),
  showWordCount<bool>(defaultValue: true),

  editorImeHeightPortrait<double>(defaultValue: 0),
  editorImeHeightLandscape<double>(defaultValue: 0),
  editorToolbarOrder<List<String>>(),
  editorToolbarHidden<List<String>>(),
  desktopEditorToolbar<List<String>>(
    defaultValue: [
      'bold',
      'italic',
      'underline',
      'strike',
      'highlight',
      'bulletList',
      'task',
      'quote',
    ],
  ),

  lockNow<bool>(defaultValue: false),

  appLockHint<bool>(),
  appLockFailCount<int>(defaultValue: 0),
  appLockLockedUntil<int>(defaultValue: 0),
  supportBiometrics<bool>(defaultValue: false),
  backendPrivacy<bool>(defaultValue: false),

  qweatherApiHost<String>(),

  assistantEnabled<bool>(defaultValue: true),
  localChatModel<String>(defaultValue: ''),
  modelSource<String>(defaultValue: ''),

  assistantActiveProviderId<String>(defaultValue: ''),

  assistantDisclaimerAccepted<bool>(defaultValue: false),

  assistantLocalDisclaimerAccepted<bool>(defaultValue: false),

  assistantReasoningEffort<String>(),

  assistantLastProviderId<String>(defaultValue: ''),

  assistantLastModelId<String>(defaultValue: ''),

  assistantPermissionMode<String>(defaultValue: 'confirm'),

  assistantUserNotes<String>(defaultValue: ''),

  assistantMemoryEnabled<bool>(defaultValue: true),

  llmPresetCache<String>(defaultValue: ''),

  llmPresetCacheAt<int>(defaultValue: 0),

  embeddingIndexIdentity<String>(),

  getWeather<bool>(defaultValue: false),

  autoWeather<bool>(defaultValue: false),

  autoPosition<bool>(defaultValue: false),

  autoNearestPlace<bool>(defaultValue: false),

  placeOrder<List<String>>(),

  mapTileSource<String>(defaultValue: ''),

  weather<List<String>>(),

  supportPath<String>(),
  cachePath<String>(),
  uuid<String>(),
  local<bool>(defaultValue: false),
  language<String>(defaultValue: 'system');

  final T? defaultValue;

  const MoodiaryKVs({this.defaultValue});

  T? get() => KVStore.instance.get<T>(name) ?? defaultValue;

  void set(T value) => KVStore.instance.set<T>(name, value);

  void remove() => KVStore.instance.remove(name);

  void copyFrom(IKVSource source, {required IKVStorage into}) {
    final value = source.get<T>(name);
    if (value != null) into.set<T>(name, value);
  }

  KVNotifier<T> getNotifier() {
    if (defaultValue == null) {
      throw StateError(
        'MoodiaryKVs.$name has no defaultValue; getNotifier() requires one.',
      );
    }
    return KVStore.instance.getNotifier<T>(name, defaultValue as T);
  }

  KVNotifier<T> getNotifierOr(T fallback) {
    return KVStore.instance.getNotifier<T>(name, defaultValue ?? fallback);
  }
}

enum MoodiarySecureKVs {
  syncDek,

  webDavOption,

  s3Option,

  // Only access through AppLockPin; a plain set(pin) would store plaintext.
  password,

  qweatherKey,

  tiandituKey,

  mcpToken;

  Future<String?> get() => SecureKVStore.instance.get(name);

  Future<void> set(String value) => SecureKVStore.instance.set(name, value);

  Future<void> remove() => SecureKVStore.instance.remove(name);
}
