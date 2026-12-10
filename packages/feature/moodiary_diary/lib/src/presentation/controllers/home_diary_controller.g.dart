// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'home_diary_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(HomeDiaryController)
final homeDiaryControllerProvider = HomeDiaryControllerFamily._();

final class HomeDiaryControllerProvider
    extends $AsyncNotifierProvider<HomeDiaryController, HomeDiaryListState> {
  HomeDiaryControllerProvider._({
    required HomeDiaryControllerFamily super.from,
    required ({String? categoryId, bool uncategorized, String? tagName})
    super.argument,
  }) : super(
         retry: null,
         name: r'homeDiaryControllerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$homeDiaryControllerHash();

  @override
  String toString() {
    return r'homeDiaryControllerProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  HomeDiaryController create() => HomeDiaryController();

  @override
  bool operator ==(Object other) {
    return other is HomeDiaryControllerProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$homeDiaryControllerHash() =>
    r'246d8ba005db4f81c03ddb66a37932cd7a5a2b6d';

final class HomeDiaryControllerFamily extends $Family
    with
        $ClassFamilyOverride<
          HomeDiaryController,
          AsyncValue<HomeDiaryListState>,
          HomeDiaryListState,
          FutureOr<HomeDiaryListState>,
          ({String? categoryId, bool uncategorized, String? tagName})
        > {
  HomeDiaryControllerFamily._()
    : super(
        retry: null,
        name: r'homeDiaryControllerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  HomeDiaryControllerProvider call({
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
  }) => HomeDiaryControllerProvider._(
    argument: (
      categoryId: categoryId,
      uncategorized: uncategorized,
      tagName: tagName,
    ),
    from: this,
  );

  @override
  String toString() => r'homeDiaryControllerProvider';
}

abstract class _$HomeDiaryController
    extends $AsyncNotifier<HomeDiaryListState> {
  late final _$args =
      ref.$arg as ({String? categoryId, bool uncategorized, String? tagName});
  String? get categoryId => _$args.categoryId;
  bool get uncategorized => _$args.uncategorized;
  String? get tagName => _$args.tagName;

  FutureOr<HomeDiaryListState> build({
    String? categoryId,
    bool uncategorized = false,
    String? tagName,
  });
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<HomeDiaryListState>, HomeDiaryListState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<HomeDiaryListState>, HomeDiaryListState>,
              AsyncValue<HomeDiaryListState>,
              Object?,
              Object?
            >;
    return element.handleCreate(
      ref,
      () => build(
        categoryId: _$args.categoryId,
        uncategorized: _$args.uncategorized,
        tagName: _$args.tagName,
      ),
    );
  }
}
