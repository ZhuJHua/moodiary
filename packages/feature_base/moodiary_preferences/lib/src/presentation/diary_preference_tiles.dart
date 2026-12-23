import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

class DiaryPreferenceTile extends ConsumerWidget {
  final MoodiaryKVs<bool> kv;
  final String title;
  final String? subtitle;

  const DiaryPreferenceTile({
    super.key,
    required this.kv,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(kvValueProvider(kv));
    return MListTile.switchTile(
      title: title,
      subtitle: subtitle,
      value: value,
      onChanged: (v) => kv.set(v),
    );
  }
}

class WeatherPreferenceTile extends ConsumerWidget {
  final MoodiaryKVs<bool> kv;
  final String title;
  final String subtitle;

  const WeatherPreferenceTile({
    super.key,
    required this.kv,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = ref
        .watch(secretKvProvider(MoodiarySecureKVs.qweatherKey))
        .value;
    final host = ref.watch(kvValueOrProvider(MoodiaryKVs.qweatherApiHost, ''));
    final ready = host.trim().isNotEmpty && (key?.trim().isNotEmpty ?? false);
    if (ready) {
      return DiaryPreferenceTile(kv: kv, title: title, subtitle: subtitle);
    }
    return MListTile(
      title: title,
      subtitle: context.l10n.app.qweatherRequired,
      secondaryTrailing: Text(
        context.l10n.app.qweatherSetup,
        style: context.theme.typography.bodyMedium.textMuted,
      ),
      trailing: const Icon(LucideIcons.chevronRight),
      onTap: () => const ServicesRoute().push(context),
    );
  }
}
