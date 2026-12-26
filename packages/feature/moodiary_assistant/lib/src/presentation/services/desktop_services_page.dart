import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

class DesktopServicesPage extends ConsumerWidget {
  const DesktopServicesPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final source = MapTileSource.of(
      ref.watch(kvValueProvider(MoodiaryKVs.mapTileSource)),
    );
    final host = ref.watch(kvValueOrProvider(MoodiaryKVs.qweatherApiHost, ''));
    return DesktopSettingsPage(
      title: context.l10n.app.services,
      slivers: [
        MSliverSettingGroup(
          title: context.l10n.app.servicesQweather,
          children: [
            _DesktopSecretTile(
              kv: .qweatherKey,
              title: context.l10n.assistant.modelProviderApiKey,
            ),
            MListTile(
              title: context.l10n.app.servicesApiHost,
              secondaryTrailing: _ServiceValue(host),
              trailing: const Icon(LucideIcons.chevronRight),
              onTap: () async {
                final value = await MAlert.prompt(
                  context,
                  title: context.l10n.app.servicesApiHost,
                  initialValue: host,
                  hintText: context.l10n.app.servicesQweatherHostHint,
                  confirmLabel: context.l10n.common.save,
                  showCloseButton: true,
                );
                if (value == null) return;
                MoodiaryKVs.qweatherApiHost.set(value);
                toast.success(message: l10n.app.servicesSaved);
              },
            ),
          ],
        ),
        MSliverSettingGroup(
          title: context.l10n.app.servicesMap,
          children: [
            MListSubgroup(
              parent: MListTile.select<MapTileSource>(
                title: context.l10n.diary.mapSource,
                value: source,
                placeholder: context.l10n.common.notConfigured,
                options: [
                  for (final item in MapTileSource.values)
                    MSelectOption(value: item, label: item.label(context)),
                ],
                onChanged: (next) => MoodiaryKVs.mapTileSource.set(next.name),
              ),
              children: [
                if (source == .tianditu)
                  _DesktopSecretTile(
                    kv: .tiandituKey,
                    title: context.l10n.diary.mapTiandituKey,
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _ServiceValue extends StatelessWidget {
  const _ServiceValue(this.value);
  final String value;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 260),
    child: Text(
      value.isEmpty ? context.l10n.common.notConfigured : value,
      style: context.theme.typography.bodyMedium.textMuted,
      maxLines: 1,
      overflow: .ellipsis,
    ),
  );
}

class _DesktopSecretTile extends ConsumerWidget {
  const _DesktopSecretTile({required this.kv, required this.title});
  final MoodiarySecureKVs kv;
  final String title;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final secret = ref.watch(secretKvProvider(kv));
    final value = secret.value ?? '';
    final weather = kv == .qweatherKey;
    return MListTile(
      title: title,
      secondaryTrailing: secret.isLoading
          ? const MSpinner()
          : _ServiceValue(
              secret.hasError
                  ? context.l10n.common.loadFailed
                  : value.isEmpty
                  ? ''
                  : context.l10n.common.configured,
            ),
      trailing: const Icon(LucideIcons.chevronRight),
      onTap: secret.isLoading
          ? null
          : () async {
              final result = await MAlert.prompt(
                context,
                title: weather
                    ? context.l10n.app.servicesQweatherKeyTitle
                    : title,
                icon: LucideIcons.key,
                message: weather
                    ? context.l10n.app.servicesQweatherKeyHint
                    : null,
                label: title,
                initialValue: value,
                obscureText: true,
                showClear: true,
                showCloseButton: true,
                confirmLabel: context.l10n.common.save,
              );
              if (result == null || !context.mounted) return;
              try {
                if (result.isEmpty) {
                  await kv.remove();
                } else {
                  await kv.set(result);
                }
                if (!context.mounted) return;
                ref.invalidate(secretKvProvider(kv));
                toast.success(message: context.l10n.app.servicesSaved);
              } catch (e, s) {
                logger.e('保存 $kv 失败', error: e, stackTrace: s);
                toast.error(message: context.l10n.app.servicesSaveFailed);
              }
            },
    );
  }
}
