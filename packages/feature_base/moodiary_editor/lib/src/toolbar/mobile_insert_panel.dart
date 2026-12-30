import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_utils/moodiary_utils.dart';

import '../application/recording_controller.dart';
import 'insert_item.dart';
import 'mobile_panel.dart';
import 'mobile_toolbar_button.dart';
import 'recording_status.dart';

class MobileInsertPanel extends StatelessWidget {
  final MobilePhotoSource? photos;
  final bool inTable;
  final bool canTakePhoto;
  final ValueChanged<InsertItem> onInsert;
  final RecordingController? recording;

  const MobileInsertPanel({
    super.key,
    required this.inTable,
    required this.canTakePhoto,
    required this.onInsert,
    this.recording,
    this.photos,
  });

  @override
  Widget build(BuildContext context) {
    final large = MobilePanel.largeText(context);
    Widget action(InsertItem item, {bool prominent = false}) =>
        MobilePanelAction(
          label: item.label(context),
          icon: item.icon,
          prominent: prominent,
          onTap: () => onInsert(item),
        );
    final files = [action(.video), action(.audio), action(.attachment)];
    final blocks = [
      for (final item in InsertItem.values)
        if (!item.media && !(inTable && item == .table)) action(item),
    ];
    final controller = recording;
    Widget button([String? status]) => _RecordButton(
      large: large,
      status: status,
      onTap: () => onInsert(.record),
    );
    final record = controller == null
        ? button()
        : ListenableBuilder(
            listenable: Listenable.merge([controller, controller.seconds]),
            builder: (context, _) => button(
              controller.active
                  ? '${recordingStatus(context.l10n, controller)} ${TimeFormat.mediaDuration(controller.elapsed)}'
                  : null,
            ),
          );
    return MobilePanel(
      rows: [
        if (photos case final source?)
          SizedBox(
            height: large ? 128 : 112,
            child: LayoutBuilder(
              builder: (context, box) => Row(
                crossAxisAlignment: .stretch,
                spacing: MobilePanel.gap,
                children: [
                  SizedBox(
                    // Two of the bottom row's six columns.
                    width: (box.maxWidth - 2 * MobilePanel.gap) / 3,
                    child: Column(
                      crossAxisAlignment: .stretch,
                      spacing: MobilePanel.gap,
                      children: [
                        for (final item in [
                          if (canTakePhoto) InsertItem.camera,
                          InsertItem.gallery,
                        ])
                          Expanded(
                            child: MobilePanelAction(
                              label: item.label(context),
                              icon: item.icon,
                              horizontal: true,
                              onTap: () => onInsert(item),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(child: MobilePhotoStrip(source: source)),
                ],
              ),
            ),
          )
        else
          MobilePanel.row(large ? 128 : 112, [
            if (canTakePhoto) action(.camera, prominent: true),
            action(.gallery, prominent: true),
          ]),
        if (large) ...[
          MobilePanel.row(76, [record]),
          MobilePanel.row(84, files),
          MobilePanel.row(84, blocks.take(3).toList()),
          MobilePanel.row(84, blocks.skip(3).toList()),
        ] else ...[
          MobilePanel.row(66, [record, MobilePanel.cells(files)]),
          MobilePanel.row(62, blocks),
        ],
      ],
    );
  }
}

class _RecordButton extends StatelessWidget {
  const _RecordButton({required this.large, required this.onTap, this.status});

  final String? status;

  final bool large;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final label = status ?? context.l10n.editor.toolbar.record;
    return MobileToolbarButton(
      label: label,
      onTap: onTap,
      child: Padding(
        padding: const .symmetric(horizontal: 8),
        child: Row(
          mainAxisAlignment: .center,
          spacing: 8,
          children: [
            Container(
              width: large ? 44 : 36,
              height: large ? 44 : 36,
              decoration: BoxDecoration(
                color: colors.blocks.soft,
                shape: .circle,
              ),
              child: Icon(
                LucideIcons.mic,
                color: colors.blocks.onSoft,
                size: 20,
              ),
            ),
            Flexible(
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .start,
                children: [
                  FittedBox(
                    fit: .scaleDown,
                    child: Text(
                      label,
                      style: context.theme.typography.labelLarge.emphasized
                          .withColor(colors.text),
                    ),
                  ),
                  if (!large || status != null)
                    Flexible(
                      child: FittedBox(
                        fit: .scaleDown,
                        child: Text(
                          status == null
                              ? context.l10n.editor.toolbar.recordHint
                              : context.l10n.editor.recording.returnHint,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
