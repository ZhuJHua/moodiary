import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_media/moodiary_media.dart';

class ImageOptimizeTile extends ConsumerStatefulWidget {
  const ImageOptimizeTile({super.key});

  @override
  ConsumerState<ImageOptimizeTile> createState() => _ImageOptimizeTileState();
}

class _ImageOptimizeTileState extends ConsumerState<ImageOptimizeTile> {
  bool _running = false;

  @override
  Widget build(BuildContext context) {
    return MListTile(
      leading: const Icon(LucideIcons.images),
      title: context.l10n.app.imageOptimizeTitle,
      subtitle: context.l10n.app.imageOptimizeSubtitle,
      trailing: _running
          ? const MSpinner()
          : const Icon(LucideIcons.chevronRight),
      onTap: _running ? null : _confirmAndRun,
    );
  }

  Future<void> _confirmAndRun() async {
    setState(() => _running = true);
    try {
      await optimizeDiaryImages(context, ref);
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }
}
