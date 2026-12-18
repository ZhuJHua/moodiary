import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/moodiary_assistant.dart';
import 'package:moodiary_components/moodiary_components.dart'
    show diaryShareHandlerProvider;
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_media/moodiary_media.dart';
import 'package:moodiary_models/moodiary_models.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

import '../window/desktop_window.dart';
import '../window/image_transfer.dart';
import '../window/media_export.dart';
import '../window/window_bar.dart';
import 'calendar_page.dart';
import 'copy_diary_text.dart';
import 'desktop_dates.dart';
import 'diary_workspace.dart';
import 'file_drop.dart';
import 'navigation.dart';
import 'recycle_page.dart';
import 'search_page.dart';

class DesktopShell extends ConsumerWidget {
  const DesktopShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nav = DesktopScope.of(context);
    final mediaDetails = ref.watch(
      kvValueProvider(MoodiaryKVs.desktopMediaDetails),
    );
    final gridSize = ref.watch(kvValueProvider(MoodiaryKVs.desktopMediaGrid));
    final categoryCount =
        ref.watch(categoryControllerProvider).value?.length ?? 0;
    final tagCount =
        ref
            .watch(tagsByIdProvider)
            .value
            ?.values
            .where((tag) => !tag.deleted)
            .map((tag) => tag.name)
            .toSet()
            .length ??
        0;
    final placeCount = ref.watch(placeControllerProvider).value?.length ?? 0;
    final OrganizerHost organizer = (
      showDiaries: () => nav.select(.diaries),
      writeDiary: nav.create,
      diaryRow: (diary) => _OrganizerDiaryRow(diary: diary),
    );
    void openDiary(String id) {
      ref.read(homeDiaryFilterProvider.notifier).reset();
      nav.open(id);
    }

    return SectionDeck(
      selected: nav.section,
      results: nav.results,
      collapsed: nav.collapsed,
      select: nav.select,
      onOpenSettings: () => nav.settings(),
      counts: {
        DesktopSection.categories: categoryCount,
        DesktopSection.tags: tagCount,
        DesktopSection.places: placeCount,
      },
      builder: (section) => switch (section) {
        .diaries => Stack(
          fit: StackFit.expand,
          children: [
            Offstage(
              offstage: nav.graphVisible,
              child: ExcludeFocus(
                excluding: nav.graphVisible,
                child: DiaryWorkspace(
                  newDiary: nav.newDiary,
                  openRequest: nav.openRequest,
                  openId: nav.openId,
                  draftDay: nav.draftDay,
                ),
              ),
            ),
            if (nav.graphVisible)
              DesktopDiaryGraphPage(
                centerId: nav.graphCenter,
                details: nav.graphDetails,
                back: () => nav.select(.diaries),
                openDiary: openDiary,
                create: nav.create,
              ),
          ],
        ),
        .calendar => DesktopCalendarPage(
          key: ValueKey(nav.calendarRequest?.sequence),
          initialDay: nav.calendarRequest?.date,
        ),
        .insights => DesktopMoodInsightsPage(
          details: nav.insightDetails,
          showDetails: nav.toggleInsightDetails,
          calendar: nav.showCalendar,
          create: nav.create,
          diaryRow: (diary, compact) => Consumer(
            builder: (context, ref, _) => DesktopDiaryTile(
              row: DiaryListRow.fromDiary(
                diary,
                ref.watch(placeMapProvider)[diary.placeId]?.name,
              ),
              lines: compact ? 2 : 3,
              leadingMood: compact,
              thumbnail: compact ? 48 : null,
              coverHeight: compact ? null : 132,
              date: formatDesktopClock(diary.time),
              onTap: () => openDiary(diary.id),
            ),
          ),
        ),
        .media => DesktopMediaPage(
          key: ValueKey(nav.mediaRequest?.sequence),
          initialType: nav.mediaRequest?.type ?? .image,
          initialDiaryId: nav.mediaRequest?.diaryId,
          initialFileName: nav.mediaRequest?.fileName,
          hideDetails: () => MoodiaryKVs.desktopMediaDetails.set(false),
          locked: desktopWindow.locked,
          details: mediaDetails,
          onDetailsAvailable: nav.setMediaDetailsAvailable,
          gridSize: gridSize,
          onGridSize: MoodiaryKVs.desktopMediaGrid.set,
          openDiary: nav.open,
          pickFolder: () async =>
              (await FilePicker.pickDirectory())?.toFilePath(),
          saveFile: saveDesktopMedia,
          copyImage: copyDesktopImage,
          viewerBar: (child) => ViewerWindowBar(child: child),
          fullScreen: () => desktopWindow.fullScreen,
          setFullScreen: desktopWindow.setFullScreen,
        ),
        .assistant => DesktopAssistantPage(
          active: nav.section == .assistant && !nav.results,
          openSettings:
              nav.onAssistantSettings ??
              (path, {providerId}) => nav.settings(path),
          settingsRevision: nav.settingsRevision,
          citation: nav.assistantCitation,
          pasteImage: pasteDesktopImage,
          imageDropRegion: (child, onFiles) => ImageDropRegion(
            accepts: DropKind.editorFiles,
            onFiles: onFiles,
            child: child,
          ),
          openDiary: nav.open,
        ),
        .categories => DesktopCategoryPage(
          host: organizer,
          findRequest: nav.findRequest(section),
        ),
        .tags => DesktopTagPage(
          host: organizer,
          findRequest: nav.findRequest(section),
        ),
        .places => DesktopPlacePage(
          guardChange: nav.guardPlaceChange,
          host: organizer,
          findRequest: nav.findRequest(section),
        ),
        .recycle => const DesktopRecyclePage(),
      },
    );
  }
}

/// Lazily mount the roots, keeping each section's scroll position, focus
/// scope and nested navigation alive across section switches.
class SectionDeck extends StatefulWidget {
  const SectionDeck({
    super.key,
    required this.selected,
    required this.collapsed,
    required this.select,
    required this.builder,
    this.onOpenSettings,
    this.results = false,
    this.counts = const {},
  });

  final DesktopSection selected;
  final bool results;
  final bool collapsed;
  final ValueChanged<DesktopSection> select;
  final VoidCallback? onOpenSettings;
  final Widget Function(DesktopSection) builder;
  final Map<DesktopSection, int> counts;

  @override
  State<SectionDeck> createState() => _SectionDeckState();
}

class _SectionDeckState extends State<SectionDeck> {
  final visited = <DesktopSection>{};

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    visited.add(widget.selected);
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;
    final density = theme.density;
    final platform = theme.platform;
    return ColoredBox(
      color: colors.background,
      child: LayoutBuilder(
        builder: (context, box) {
          final rail = isDesktopSidebarRail(
            box.maxWidth,
            collapsed: widget.collapsed,
          );
          final nav = DesktopScope.maybeOf(context);
          Widget sidebar(bool rail) {
            Widget footerAction({
              required IconData icon,
              required String label,
              required bool selected,
              required VoidCallback onTap,
              ShortcutActivator? shortcut,
            }) {
              if (rail) {
                return MIconButton(
                  tooltip: label,
                  shortcut: shortcut,
                  tone: selected ? .tonal : .plain,
                  foregroundColor: colors.text,
                  icon: Icon(icon, size: density.iconLg),
                  onPressed: onTap,
                );
              }
              return MTooltip(
                message: shortcut != null ? label : '',
                excludeFromSemantics: true,
                beside: true,
                shortcut: shortcut,
                child: Semantics(
                  button: true,
                  selected: selected,
                  child: MInkWell(
                    semanticButton: false,
                    focusIndicator: .inset,
                    borderRadius: BorderRadius.circular(
                      MuiRadius.forHeight(32),
                    ),
                    backgroundColor: selected
                        ? colors.selected
                        : MColors.transparent,
                    hoverColor: selected ? colors.fillHover : colors.fill,
                    pressedColor: selected
                        ? colors.fillPressed
                        : colors.fillHover,
                    onTap: onTap,
                    child: Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(minHeight: 32),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        spacing: 8,
                        children: [
                          Icon(icon, size: density.iconLg, color: colors.text),
                          Expanded(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  (selected
                                          ? typography.bodyMedium.emphasized
                                          : typography.bodyMedium)
                                      .text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }

            Widget footer() => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: rail
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.stretch,
              children: [
                // Full-bleed: the sidebar pads its content by 8 on both sides.
                SizedBox(
                  height: MDivider.strokeOf(context),
                  child: OverflowBox(
                    maxWidth: rail ? MNavRail.width : MSidebar.width,
                    minWidth: rail ? MNavRail.width : MSidebar.width,
                    child: const MDivider(),
                  ),
                ),
                const SizedBox(height: 8),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    footerAction(
                      icon: DesktopSection.recycle.icon,
                      label: DesktopSection.recycle.label(t),
                      shortcut: MKeys.primary(
                        DesktopSection.keys.last,
                        platform: platform,
                      ),
                      selected: widget.selected == DesktopSection.recycle,
                      onTap: () => widget.select(DesktopSection.recycle),
                    ),
                    footerAction(
                      icon: LucideIcons.settings,
                      label: t.app.settingsTitle,
                      selected: false,
                      shortcut: MKeys.primary(
                        LogicalKeyboardKey.comma,
                        platform: platform,
                      ),
                      onTap: () {
                        nav?.showDrawer(null);
                        widget.onOpenSettings?.call();
                      },
                    ),
                  ],
                ),
              ],
            );

            final topSections = DesktopSection.values.take(
              DesktopSection.recycle.index,
            );
            return MSidebar(
              collapsed: rail,
              groupHeadings: {
                DesktopSection.categories.index: t.desktop.organize,
              },
              destinations: [
                for (final item in topSections)
                  MNavDestination(
                    icon: Icon(item.icon),
                    label: item.label(t),
                    badge: !rail && (widget.counts[item] ?? 0) > 0
                        ? Text(
                            '${widget.counts[item]}',
                            style: typography.bodySmall.textMuted.tabular,
                          )
                        : null,
                    shortcut: item.index < DesktopSection.keys.length
                        ? MKeys.primary(
                            DesktopSection.keys[item.index],
                            platform: platform,
                          )
                        : null,
                  ),
              ],
              selectedIndex:
                  widget.selected.index < DesktopSection.recycle.index
                  ? widget.selected.index
                  : -1,
              onDestinationSelected: (index) =>
                  widget.select(DesktopSection.values[index]),
              footer: footer(),
              collapsedFooter: footer(),
            );
          }

          return MDockedPane(
            overlayOnly: true,
            side: .start,
            collapsed:
                box.maxWidth >= sidebarBreakpoint || nav?.drawer != .sidebar,
            width: MSidebar.width,
            onOverlayDismiss: () => nav?.showDrawer(null),
            pane: sidebar(false),
            child: Row(
              children: [
                sidebar(rail),
                const MDivider.vertical(),
                Expanded(
                  child: IndexedStack(
                    index: widget.results
                        ? DesktopSection.values.length
                        : widget.selected.index,
                    children: [
                      for (final item in DesktopSection.values)
                        if (visited.contains(item))
                          TickerMode(
                            enabled: !widget.results && item == widget.selected,
                            child: ExcludeFocus(
                              excluding:
                                  widget.results || item != widget.selected,
                              child: FocusScope(
                                child: PrimaryScrollController.none(
                                  child: widget.builder(item),
                                ),
                              ),
                            ),
                          )
                        else
                          const SizedBox.shrink(),
                      if (widget.results) const DesktopSearchPage(),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _OrganizerDiaryRow extends ConsumerWidget {
  const _OrganizerDiaryRow({required this.diary});
  final DiarySummary diary;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nav = DesktopScope.of(context);
    final t = context.l10n;
    final row = DiaryListRow.fromSummary(
      diary,
      ref.watch(placeByIdProvider(diary.placeId))?.name,
    );
    void open() {
      ref.read(diarySelectionProvider.notifier).clear();
      ref.read(homeDiaryFilterProvider.notifier).reset();
      nav.open(row.id);
    }

    return DesktopDiaryTile(
      row: row,
      onTap: open,
      lines: 2,
      thumbnail: 76,
      spacing: 6,
      date:
          '${nav.section == .places ? formatDesktopFullDate(context, row.time) : formatDesktopMonthDay(context, row.time)} ${formatDesktopClock(row.time)}',
      entries: [
        MMenuEntry(
          value: 'open',
          label: t.desktop.openDiary,
          icon: LucideIcons.bookOpen,
          onSelected: open,
        ),
        MMenuEntry(
          value: 'copy',
          label: t.desktop.copyText,
          icon: LucideIcons.copy,
          onSelected: () => copyDiaryText(context, row.id),
        ),
        MMenuEntry(
          value: 'export',
          label: t.desktop.exportDiary,
          icon: LucideIcons.share,
          onSelected: () =>
              ref.read(diaryShareHandlerProvider)(context, row.id),
        ),
        const MMenuDivider(),
        MMenuEntry(
          value: 'recycle',
          label: t.desktop.recycleDiary,
          icon: LucideIcons.trash2,
          isDestructive: true,
          onSelected: () => nav.recycleEntry?.call(row.id),
        ),
      ],
    );
  }
}
