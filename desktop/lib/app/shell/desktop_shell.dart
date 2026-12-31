import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_assistant/moodiary_assistant.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_data/moodiary_data.dart';
import 'package:moodiary_diary/moodiary_diary.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_local_ai/moodiary_local_ai.dart';
import 'package:moodiary_media/moodiary_media.dart';
import 'package:moodiary_router/moodiary_router.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:mui/mui.dart';

import '../i18n/localizations.dart';
import '../window/desktop_window.dart';
import '../window/window_bar.dart';
import 'desktop_scope.dart';
import 'navigation.dart';

class DesktopShell extends ConsumerWidget {
  const DesktopShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nav = DesktopScope.of(context);
    final host = DesktopScope.hostOf(context);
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
    final DesktopOrganizerHost organizer = (
      showDiaries: () => nav.select(.diaries),
      writeDiary: nav.create,
      onOpenDiary: nav.open,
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
      onOpenSettings: () => host.onOpenSettings(null),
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
              child: TickerMode(
                enabled: !nav.graphVisible,
                child: ExcludeFocus(
                  excluding: nav.graphVisible,
                  child: DesktopDiaryWorkspace(
                    newDiary: nav.newDiary,
                    openRequest: nav.openRequest,
                    openId: nav.openId,
                    draftDay: nav.draftDay,
                  ),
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
          details: nav.calendarDetails,
        ),
        .insights => DesktopMoodInsightsPage(
          details: nav.insightDetails,
          showDetails: nav.toggleInsightDetails,
          calendar: nav.showCalendar,
          create: nav.create,
          onOpenDiary: openDiary,
        ),
        .media => DesktopMediaPage(
          key: ValueKey(nav.mediaRequest?.sequence),
          initialType: nav.mediaRequest?.type ?? .image,
          initialDiaryId: nav.mediaRequest?.diaryId,
          initialFileName: nav.mediaRequest?.fileName,
          hideDetails: () => MoodiaryKVs.desktopMediaDetails.set(false),
          locked: desktopWindow.locked,
          details: mediaDetails,
          gridSize: gridSize,
          onGridSize: MoodiaryKVs.desktopMediaGrid.set,
          openDiary: nav.open,
          viewerBar: (child) => ViewerWindowBar(child: child),
          fullScreen: () => desktopWindow.fullScreen,
          setFullScreen: desktopWindow.setFullScreen,
        ),
        .assistant => DesktopAssistantPage(
          active: nav.section == .assistant && !nav.results,
          collapsed: nav.assistantListHidden,
          onToggleCollapsed: nav.toggleAssistantList,
          openSettings: (path, {providerId}) => host.onOpenSettings(
            path,
            params: providerId == null
                ? null
                : AssistantProviderEditRoute(id: providerId).params,
          ),
          session: nav.assistantSession,
          settingsRevision: nav.settingsRevision,
          citation: nav.assistantCitation,
          openDiary: nav.open,
          localStarter: const LocalModelStarter(),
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
          guardChange: host.guardPlaceChange,
          host: organizer,
          findRequest: nav.findRequest(section),
        ),
        .recycle => const DesktopRecyclePage(),
      },
    );
  }
}

/// Mount roots lazily and keep them alive across section switches.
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
    visited.add(widget.selected);
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;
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
          final footer = _SectionSidebarFooter(
            recycleSelected: widget.selected == DesktopSection.recycle,
            onSelectRecycle: () => widget.select(DesktopSection.recycle),
            onOpenSettings: () {
              nav?.showDrawer(null);
              widget.onOpenSettings?.call();
            },
          );
          Widget sidebar(bool rail) {
            final topSections = DesktopSection.values.take(
              DesktopSection.recycle.index,
            );
            return MSidebar(
              collapsed: rail,
              newAction: nav == null
                  ? null
                  : MNavAction(
                      icon: const Icon(LucideIcons.squarePen),
                      tooltip: context.l10n.app.homePageAddDiaryButton,
                      shortcut: MKeys.primary(
                        LogicalKeyboardKey.keyN,
                        platform: platform,
                      ),
                      onPressed: () {
                        nav.showDrawer(null);
                        nav.create();
                      },
                    ),
              groupHeadings: {
                DesktopSection.categories.index: context.desktopL10n.organize,
              },
              destinations: [
                for (final item in topSections)
                  MNavDestination(
                    icon: Icon(item.icon),
                    label: item.label(context),
                    badge: (widget.counts[item] ?? 0) > 0
                        ? Text(
                            '${widget.counts[item]}',
                            style: typography.bodySmall.textMuted.tabular,
                          )
                        : null,
                    showBadgeOnRail: false,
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
              footer: footer,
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

class _SectionSidebarFooter extends StatelessWidget {
  const _SectionSidebarFooter({
    required this.recycleSelected,
    required this.onSelectRecycle,
    required this.onOpenSettings,
  });

  final bool recycleSelected;
  final VoidCallback onSelectRecycle;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final colors = theme.colors;
    final typography = theme.typography;
    final density = theme.density;
    final platform = theme.platform;
    return LayoutBuilder(
      builder: (context, footerBox) {
        final itemSize = density.controlMd;
        const fullInner = MSidebar.width - 16.0;
        final progress =
            ((footerBox.maxWidth - itemSize) / (fullInner - itemSize)).clamp(
              0.0,
              1.0,
            );
        final isCollapsed = progress == 0.0;
        final preferRail = progress < 0.5;
        final labelOpacity = ((progress - 0.28) / 0.72).clamp(0.0, 1.0);
        final railSidePad = ((MNavRail.width - itemSize) / 2).clamp(0.0, 24.0);
        final sidePad = lerpDouble(railSidePad, 8.0, progress)!;
        final bleedWidth = footerBox.maxWidth + sidePad * 2;
        final radius = BorderRadius.circular(MuiRadius.forHeight(itemSize));

        Widget action({
          required IconData icon,
          required String label,
          required bool selected,
          required VoidCallback onTap,
          ShortcutActivator? shortcut,
        }) {
          return MTooltip(
            message: preferRail || shortcut != null ? label : '',
            excludeFromSemantics: true,
            beside: true,
            shortcut: shortcut,
            child: Semantics(
              button: true,
              selected: selected,
              label: isCollapsed ? label : null,
              child: MInkWell(
                semanticButton: false,
                focusIndicator: preferRail ? .ring : .inset,
                borderRadius: radius,
                backgroundColor: selected
                    ? colors.selected
                    : MColors.transparent,
                hoverColor: selected ? colors.selected : colors.fill,
                pressedColor: selected ? colors.fillPressed : colors.fillHover,
                onTap: onTap,
                child: SizedBox(
                  width: double.infinity,
                  height: itemSize,
                  child: isCollapsed
                      ? Center(
                          child: Icon(
                            icon,
                            size: density.iconLg,
                            color: colors.text,
                          ),
                        )
                      : ClipRect(
                          child: OverflowBox(
                            alignment: AlignmentDirectional.centerStart,
                            minWidth: fullInner,
                            maxWidth: fullInner,
                            child: SizedBox(
                              width: fullInner,
                              height: itemSize,
                              child: Row(
                                children: [
                                  SizedBox.square(
                                    dimension: itemSize,
                                    child: Center(
                                      child: Icon(
                                        icon,
                                        size: density.iconLg,
                                        color: colors.text,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Opacity(
                                      opacity: labelOpacity,
                                      child: Padding(
                                        padding:
                                            const EdgeInsetsDirectional.only(
                                              end: 8,
                                            ),
                                        child: Text(
                                          label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style:
                                              (selected
                                                      ? typography
                                                            .bodyMedium
                                                            .emphasized
                                                      : typography.bodyMedium)
                                                  .text,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                ),
              ),
            ),
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: MDivider.strokeOf(context),
              child: OverflowBox(
                maxWidth: bleedWidth,
                minWidth: bleedWidth,
                child: const MDivider(),
              ),
            ),
            const SizedBox(height: 8),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 4,
              children: [
                action(
                  icon: DesktopSection.recycle.icon,
                  label: DesktopSection.recycle.label(context),
                  shortcut: MKeys.primary(
                    DesktopSection.keys.last,
                    platform: platform,
                  ),
                  selected: recycleSelected,
                  onTap: onSelectRecycle,
                ),
                action(
                  icon: LucideIcons.settings,
                  label: context.l10n.app.settingsTitle,
                  selected: false,
                  shortcut: MKeys.primary(
                    LogicalKeyboardKey.comma,
                    platform: platform,
                  ),
                  onTap: onOpenSettings,
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
