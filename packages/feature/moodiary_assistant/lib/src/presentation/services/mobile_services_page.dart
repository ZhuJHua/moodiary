import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_preferences/moodiary_preferences.dart';
import 'package:moodiary_storage/moodiary_storage.dart';

import 'assistant_summary_tile.dart';

class MobileServicesPage extends ConsumerWidget {
  const MobileServicesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MScaffold(
      appBar: MAppBar(title: Text(context.l10n.app.services)),
      body: Padding(
        padding: const .symmetric(horizontal: 8.0),
        child: CustomScrollView(
          slivers: [
            const _AiSection(),
            const _QweatherSection(),
            const _MapSection(),
            SliverGap(context.safeBottom),
          ],
        ),
      ),
    );
  }
}

class _AiSection extends ConsumerWidget {
  const _AiSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(kvValueProvider(MoodiaryKVs.assistantEnabled))) {
      return const SliverToBoxAdapter();
    }
    return MSliverSettingGroup(
      title: context.l10n.app.servicesAssistant,
      children: const [AssistantSummaryTile()],
    );
  }
}

class _QweatherSection extends ConsumerWidget {
  const _QweatherSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.theme.colors;
    return MSliverSettingGroup(
      title: context.l10n.app.servicesQweather,
      children: [
        _SecretKvTile(
          kv: .qweatherKey,
          title: context.l10n.assistant.modelProviderApiKey,
          leading: Icon(LucideIcons.key, color: scheme.textMuted),
        ),
        _KvTile(
          kv: .qweatherApiHost,
          title: context.l10n.app.servicesApiHost,
          subtitleWhenEmpty: context.l10n.app.servicesQweatherHostHint,
          leading: Icon(LucideIcons.server, color: scheme.textMuted),
        ),
      ],
    );
  }
}

class _MapSection extends ConsumerWidget {
  const _MapSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = context.theme.colors;
    final value = ref.watch(kvValueProvider(MoodiaryKVs.mapTileSource));
    final source = MapTileSource.of(value);
    return MSliverSettingGroup(
      title: context.l10n.app.servicesMap,
      children: [
        MListSubgroup(
          parent: MListTile.select<MapTileSource>(
            leading: Icon(LucideIcons.layers, color: scheme.textMuted),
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
              _SecretKvTile(
                kv: .tiandituKey,
                title: context.l10n.diary.mapTiandituKey,
              ),
          ],
        ),
      ],
    );
  }
}

class _KvTile extends ConsumerWidget {
  final MoodiaryKVs<String> kv;
  final String title;
  final Widget? leading;
  final String? subtitleWhenEmpty;

  const _KvTile({
    required this.kv,
    required this.title,
    this.leading,
    this.subtitleWhenEmpty,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(kvValueOrProvider(kv, ''));
    return SettingInputTile(
      title: title,
      leading: leading,
      value: value,
      subtitle: value.isEmpty
          ? (subtitleWhenEmpty ?? context.l10n.common.notConfigured)
          : context.l10n.common.configured,
      onValue: (v) async {
        kv.set(v);
        toast.success(message: l10n.app.servicesSaved);
      },
    );
  }
}

class _SecretKvTile extends ConsumerWidget {
  final MoodiarySecureKVs kv;
  final String title;
  final Widget? leading;

  const _SecretKvTile({required this.kv, required this.title, this.leading});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(secretKvProvider(kv)).value ?? '';
    return SettingInputTile(
      title: title,
      leading: leading,
      value: value,
      subtitle: value.isEmpty
          ? context.l10n.common.notConfigured
          : context.l10n.common.configured,
      onValue: (v) async {
        try {
          await kv.set(v);
        } catch (e, s) {
          logger.e('保存 $kv 失败', error: e, stackTrace: s);
          toast.error(message: l10n.app.servicesSaveFailed);
          return;
        }
        if (!context.mounted) return;
        ref.invalidate(secretKvProvider(kv));
        toast.success(message: l10n.app.servicesSaved);
      },
    );
  }
}
