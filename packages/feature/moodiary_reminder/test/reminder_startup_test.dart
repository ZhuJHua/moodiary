import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodiary_native/moodiary_native.dart';
import 'package:moodiary_reminder/moodiary_reminder.dart';

class _Reminders extends Fake implements ReminderService {
  int calls = 0;

  @override
  Future<void> initialize() async {
    calls++;
    throw StateError('unavailable');
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  test('unsupported platforms skip native reminders', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final container = ProviderContainer.test(retry: (_, _) => null);
    final ref = container.read(Provider<Ref>((ref) => ref));
    await reminderStartupContribution.onDataStart!(ref);
    await reminderStartupContribution.onReset!.run(ref);
    expect(ref.read(reminderServiceProvider.exists), isFalse);
  });

  for (final platform in [
    TargetPlatform.android,
    TargetPlatform.iOS,
    TargetPlatform.macOS,
    TargetPlatform.windows,
  ]) {
    group(platform.name, () {
      setUp(() {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
      });
      test('reminder initialization failure does not block startup', () async {
        final reminders = _Reminders();
        final container = ProviderContainer.test(
          retry: (_, _) => null,
          overrides: [reminderServiceProvider.overrideWithValue(reminders)],
        );
        final ref = container.read(Provider<Ref>((ref) => ref));
        await reminderStartupContribution.onDataStart!(ref);
        expect(reminders.calls, 1);
      });

      test(
        'reset cancels native reminders without starting the service',
        () async {
          const channel = BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.moodiary_native.ReminderNotificationsApi.clear',
            ReminderNotificationsApi.pigeonChannelCodec,
          );
          final messenger = binding.defaultBinaryMessenger;
          var calls = 0;
          messenger.setMockDecodedMessageHandler(channel, (_) async {
            calls++;
            return [null];
          });
          addTearDown(
            () => messenger.setMockDecodedMessageHandler(channel, null),
          );
          final container = ProviderContainer.test(retry: (_, _) => null);
          final ref = container.read(Provider<Ref>((ref) => ref));
          final reset = reminderStartupContribution.onReset!;
          expect(reset.name, 'reminders.cancel');
          await reset.run(ref);
          expect(calls, 1);
          expect(ref.read(reminderServiceProvider.exists), isFalse);
        },
      );
    });
  }
}
