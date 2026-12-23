// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'desktop_calendar_page.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(desktopCalendar)
final desktopCalendarProvider = DesktopCalendarFamily._();

final class DesktopCalendarProvider
    extends
        $FunctionalProvider<
          AsyncValue<({Map<DateTime, DayWriting>? byDay, List<Diary> diaries})>,
          ({Map<DateTime, DayWriting>? byDay, List<Diary> diaries}),
          FutureOr<({Map<DateTime, DayWriting>? byDay, List<Diary> diaries})>
        >
    with
        $FutureModifier<
          ({Map<DateTime, DayWriting>? byDay, List<Diary> diaries})
        >,
        $FutureProvider<
          ({Map<DateTime, DayWriting>? byDay, List<Diary> diaries})
        > {
  DesktopCalendarProvider._({
    required DesktopCalendarFamily super.from,
    required (DateTime, bool) super.argument,
  }) : super(
         retry: null,
         name: r'desktopCalendarProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$desktopCalendarHash();

  @override
  String toString() {
    return r'desktopCalendarProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<
    ({Map<DateTime, DayWriting>? byDay, List<Diary> diaries})
  >
  $createElement($ProviderPointer pointer) => $FutureProviderElement(pointer);

  @override
  FutureOr<({Map<DateTime, DayWriting>? byDay, List<Diary> diaries})> create(
    Ref ref,
  ) {
    final argument = this.argument as (DateTime, bool);
    return desktopCalendar(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is DesktopCalendarProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$desktopCalendarHash() => r'332e2362a1e105b678fa2e215c38f1f7d5c854bf';

final class DesktopCalendarFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<({Map<DateTime, DayWriting>? byDay, List<Diary> diaries})>,
          (DateTime, bool)
        > {
  DesktopCalendarFamily._()
    : super(
        retry: null,
        name: r'desktopCalendarProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  DesktopCalendarProvider call(DateTime start, bool year) =>
      DesktopCalendarProvider._(argument: (start, year), from: this);

  @override
  String toString() => r'desktopCalendarProvider';
}
