// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'assistant_settings.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(AssistantSessions)
final assistantSessionsProvider = AssistantSessionsProvider._();

final class AssistantSessionsProvider
    extends $AsyncNotifierProvider<AssistantSessions, List<ChatSession>> {
  AssistantSessionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'assistantSessionsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$assistantSessionsHash();

  @$internal
  @override
  AssistantSessions create() => AssistantSessions();
}

String _$assistantSessionsHash() => r'3debae31abb0baea946d1269671fa6ec5824faf4';

abstract class _$AssistantSessions extends $AsyncNotifier<List<ChatSession>> {
  FutureOr<List<ChatSession>> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<List<ChatSession>>, List<ChatSession>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<ChatSession>>, List<ChatSession>>,
              AsyncValue<List<ChatSession>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(configuredProviders)
final configuredProvidersProvider = ConfiguredProvidersProvider._();

final class ConfiguredProvidersProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<LlmProvider>>,
          List<LlmProvider>,
          FutureOr<List<LlmProvider>>
        >
    with
        $FutureModifier<List<LlmProvider>>,
        $FutureProvider<List<LlmProvider>> {
  ConfiguredProvidersProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'configuredProvidersProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$configuredProvidersHash();

  @$internal
  @override
  $FutureProviderElement<List<LlmProvider>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<LlmProvider>> create(Ref ref) {
    return configuredProviders(ref);
  }
}

String _$configuredProvidersHash() =>
    r'af3811545121149be2888beec4a2df0fec56cdb7';

@ProviderFor(ProviderList)
final providerListProvider = ProviderListProvider._();

final class ProviderListProvider
    extends
        $AsyncNotifierProvider<
          ProviderList,
          List<({bool hasKey, LlmProvider provider})>
        > {
  ProviderListProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'providerListProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$providerListHash();

  @$internal
  @override
  ProviderList create() => ProviderList();
}

String _$providerListHash() => r'9faf9dd123793815b40e3b508afa728c3e523120';

abstract class _$ProviderList
    extends $AsyncNotifier<List<({bool hasKey, LlmProvider provider})>> {
  FutureOr<List<({bool hasKey, LlmProvider provider})>> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref
            as $Ref<
              AsyncValue<List<({bool hasKey, LlmProvider provider})>>,
              List<({bool hasKey, LlmProvider provider})>
            >;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<List<({bool hasKey, LlmProvider provider})>>,
                List<({bool hasKey, LlmProvider provider})>
              >,
              AsyncValue<List<({bool hasKey, LlmProvider provider})>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(AssistantNotes)
final assistantNotesProvider = AssistantNotesProvider._();

final class AssistantNotesProvider
    extends $NotifierProvider<AssistantNotes, String> {
  AssistantNotesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'assistantNotesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$assistantNotesHash();

  @$internal
  @override
  AssistantNotes create() => AssistantNotes();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String>(value),
    );
  }
}

String _$assistantNotesHash() => r'e2ea97d798c6a17dfa13d2b18ee52cc50b1fcb2d';

abstract class _$AssistantNotes extends $Notifier<String> {
  String build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<String, String>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<String, String>,
              String,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(memoryCount)
final memoryCountProvider = MemoryCountProvider._();

final class MemoryCountProvider
    extends $FunctionalProvider<AsyncValue<int>, int, FutureOr<int>>
    with $FutureModifier<int>, $FutureProvider<int> {
  MemoryCountProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'memoryCountProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$memoryCountHash();

  @$internal
  @override
  $FutureProviderElement<int> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<int> create(Ref ref) {
    return memoryCount(ref);
  }
}

String _$memoryCountHash() => r'55d9b207af259416843aa2d8add076915a02453f';

@ProviderFor(SavedMemories)
final savedMemoriesProvider = SavedMemoriesProvider._();

final class SavedMemoriesProvider
    extends $AsyncNotifierProvider<SavedMemories, List<MemoryEntry>> {
  SavedMemoriesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'savedMemoriesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$savedMemoriesHash();

  @$internal
  @override
  SavedMemories create() => SavedMemories();
}

String _$savedMemoriesHash() => r'c225ab5f8fd5fcfdb2a6b257bd0388d1e422557d';

abstract class _$SavedMemories extends $AsyncNotifier<List<MemoryEntry>> {
  FutureOr<List<MemoryEntry>> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<List<MemoryEntry>>, List<MemoryEntry>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<MemoryEntry>>, List<MemoryEntry>>,
              AsyncValue<List<MemoryEntry>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
