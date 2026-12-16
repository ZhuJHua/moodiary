part of 'desktop_media_page.dart';

extension _MediaActions on _MediaState {
  Future<void> showOptions(BuildContext anchor) async {
    final shortcut = MKeys.primary(
      LogicalKeyboardKey.keyR,
      platform: context.theme.platform,
    );
    var size = widget.gridSize;
    await MMenu.showBuilder<void>(
      anchor,
      alignEnd: true,
      builder: (context, rebuild) {
        final t = context.l10n;
        final sizes = [t.media.compact, t.media.normal, t.media.large];
        return [
          if (type.visual) ...[
            MMenuHeader(t.media.gridSize),
            for (var i = 0; i < sizes.length; i++)
              MMenuEntry(
                value: null,
                label: sizes[i],
                selected: size == i,
                checkOnly: true,
                closeOnSelect: false,
                onSelected: () {
                  size = i;
                  widget.onGridSize(i);
                  rebuild();
                },
              ),
            const MMenuDivider(),
          ],
          MMenuHeader(t.media.maintenance),
          MMenuEntry(
            value: null,
            label: t.media.refresh,
            shortcut: shortcut,
            icon: LucideIcons.refreshCw,
            onSelected: refresh,
          ),
          MMenuEntry(
            value: null,
            label: t.media.optimize,
            icon: LucideIcons.images,
            onSelected: optimize,
          ),
        ];
      },
    );
  }

  Future<void> optimize() async {
    if (!await MAlert.confirm(
          context,
          title: l10n.app.imageOptimizeTitle,
          message: l10n.app.imageOptimizeMessage,
          confirmLabel: l10n.app.imageOptimizeStart,
        ) ||
        !mounted) {
      return;
    }
    final progress = MAlert.progress<void>(
      context,
      title: l10n.app.imageOptimizeRunning,
    );
    try {
      if (!await ref.read(openDiaryRegistryProvider).flushPendingEdits() ||
          !mounted) {
        throw StateError('Could not flush editors');
      }
      final report = await ImageOptimizer.run(
        repo: ref.read(diaryRepositoryProvider),
        decoder: ref.read(heifDecoderProvider),
        onWritten: ref.read(openDiaryRegistryProvider).reloadMedia,
        onProgress: (done, total) => progress.update(
          value: total > 0 ? done / total : null,
          label: '$done / $total',
        ),
      );
      progress.close();
      if (!mounted) return;
      refresh();
      await MAlert.notice(
        context,
        title: l10n.app.imageOptimizeDoneTitle,
        message: [
          l10n.app.imageOptimizeScanned(count: report.images),
          if (report.heicConverted > 0)
            l10n.app.imageOptimizeConverted(count: report.heicConverted),
          if (report.heicFailed > 0)
            l10n.app.imageOptimizeConvertFailed(count: report.heicFailed),
          l10n.app.imageOptimizeThumbs,
        ].join('\n'),
      );
    } catch (e, s) {
      progress.close();
      logger.e('Optimize images', error: e, stackTrace: s);
      if (mounted) toast.error(message: l10n.app.imageOptimizeFailed);
    }
  }

  Future<void> rename(MediaItem item) async {
    final kind = type;
    final dot = item.label.lastIndexOf('.');
    await MAlert.prompt(
      context,
      title: l10n.media.rename,
      confirmLabel: l10n.media.rename,
      message: l10n.media.renameHint,
      initialValue: item.label,
      initialSelection: TextSelection(
        baseOffset: 0,
        extentOffset: dot > 0 ? dot : item.label.length,
      ),
      hintText: l10n.common.name,
      validator: (value) => value.isEmpty || RegExp(r'[/\\:]').hasMatch(value)
          ? l10n.media.invalidName
          : null,
      onSubmit: (value) async {
        if (value == item.label) return null;
        final ok = await ref
            .read(mediaItemsProvider(type: kind).notifier)
            .tryRename(item.fileName, value);
        return ok ? null : l10n.media.renameFailed;
      },
    );
  }

  void recheck(MediaItem item) {
    ref.invalidate(localMediaProvider(type, item.fileName));
    if (type == .audio) ref.invalidate(audioDurationProvider(item.fileName));
  }

  Future<File?> local(MediaItem item) async {
    final info = await ref.read(localMediaProvider(type, item.fileName).future);
    if (!mounted) return null;
    if (info == null || !await info.file.exists()) {
      if (mounted) {
        recheck(item);
        toast.info(message: l10n.media.waitingSync);
      }
      return null;
    }
    return info.file;
  }

  Future<void> openWith(MediaItem item) async {
    if (opening || locked) return;
    final canDeliver = deliveryGuard();
    opening = true;
    File? staged;
    try {
      final file = await local(item);
      if (file == null || !canDeliver()) return;
      staged = await stageExternalAttachment(
        Directory(AppFiles.getCachePath('')),
        file,
        item.label,
      );
      if (!canDeliver()) return;
      if (await widget.launch(
        staged.path,
        mime: item.mime,
        canDeliver: canDeliver,
      )) {
        staged = null;
      } else if (canDeliver()) {
        toast.error(message: l10n.common.openFailed);
      }
    } catch (e, s) {
      logger.e('Open attachment', error: e, stackTrace: s);
      if (canDeliver()) toast.error(message: l10n.common.openFailed);
    } finally {
      opening = false;
      if (staged != null) {
        try {
          await AppFiles.deleteDir(staged.parent.path);
        } on FileSystemException catch (e, s) {
          logger.e('Discard unopened attachment', error: e, stackTrace: s);
        }
      }
    }
  }

  Future<void> copy(MediaItem item) async {
    if (locked) return;
    final canDeliver = deliveryGuard();
    try {
      final file = await local(item);
      if (file == null || !canDeliver()) return;
      if (widget.copyImage(file.path)) {
        toast.success(message: l10n.common.copied);
        return;
      }
    } catch (e, s) {
      logger.e('Copy image', error: e, stackTrace: s);
    }
    if (canDeliver()) toast.error(message: l10n.media.copyFailed);
  }

  Future<void> _export(
    Future<void> Function(bool Function() canDeliver) run,
  ) async {
    if (exporting || locked) return;
    final cleaned = Completer<void>();
    var cancelled = false;
    final finish = TransferScope.begin(
      context,
      .export,
      cancel: () {
        cancelled = true;
        return cleaned.future;
      },
    );
    exporting = true;
    final canDeliver = deliveryGuard();
    bool guard() => !cancelled && canDeliver();
    try {
      await run(guard);
    } catch (e, s) {
      if (cancelled) cleaned.completeError(e, s);
      logger.e('Export media', error: e, stackTrace: s);
      if (guard()) toast.error(message: l10n.media.failed(count: 1));
    } finally {
      exporting = false;
      finish?.call();
      if (!cleaned.isCompleted) cleaned.complete();
    }
  }

  Future<void> exportOne(MediaItem item) => _export((canDeliver) async {
    final file = await local(item);
    if (file == null || !canDeliver()) return;
    if (await widget.saveFile(
          file,
          attachmentShareName(item.label, item.fileName),
          canDeliver: canDeliver,
        ) &&
        canDeliver()) {
      toast.success(message: l10n.media.exported(count: 1));
    }
  });

  Future<void> exportMany() async {
    if (checking || pendingGroup != null || resolving) return;
    final selected = items
        .where(
          (item) => eligible.contains(item.id) && checked.contains(item.id),
        )
        .toList();
    if (selected.isEmpty) return;
    final kind = type;
    await _export((canDeliver) async {
      final folder = await widget.pickFolder();
      if (folder == null || !canDeliver() || !mounted) return;
      final progress = MAlert.progress<void>(
        context,
        title: l10n.media.exporting,
      );
      var skipped = 0, failed = 0, saved = 0;
      try {
        for (final item in selected) {
          try {
            final info = await ref.read(
              localMediaProvider(kind, item.fileName).future,
            );
            if (info == null || !await info.file.exists()) {
              skipped++;
            } else {
              if (!canDeliver()) return;
              if (!await widget.saveFile(
                info.file,
                attachmentShareName(item.label, item.fileName),
                folder: folder,
                canDeliver: canDeliver,
              )) {
                return;
              }
              saved++;
            }
          } catch (e, s) {
            if (!canDeliver()) rethrow;
            failed++;
            logger.e('Bulk export attachment', error: e, stackTrace: s);
          }
          if (!canDeliver()) return;
          final done = skipped + failed + saved;
          progress.update(
            value: done / selected.length,
            label: '$done / ${selected.length}',
          );
        }
      } finally {
        progress.close();
      }
      if (type == kind) changeSelection(false);
      final message = [
        if (saved > 0) l10n.media.exported(count: saved),
        if (skipped > 0) l10n.media.skipped(count: skipped),
        if (failed > 0) l10n.media.failed(count: failed),
      ].join(' · ');
      if (failed > 0) {
        toast.error(message: message);
      } else {
        toast.info(message: message);
      }
    });
  }

  Future<void> playAudio(MediaItem item, [double? fraction]) async {
    if (locked) return;
    final request = ++audioRequest;
    try {
      final file = await local(item);
      if (file == null || !mounted || request != audioRequest) return;
      if (audio?.path != file.path) {
        final next = widget.audioFactory(file.path);
        audio?.dispose();
        replaceAudio(next);
      }
      final controller = audio!;
      await controller.prepare();
      if (!mounted || request != audioRequest) return;
      if (fraction == null) {
        await controller.toggle();
      } else {
        await controller.seek(
          fraction,
          fallbackTotal: ref.read(audioDurationProvider(item.fileName)).value,
        );
      }
    } catch (e, s) {
      logger.e('Play audio', error: e, stackTrace: s);
      if (mounted) toast.error(message: l10n.common.openFailed);
    }
  }

  Future<void> openItem(MediaItem item) async {
    if (type == .audio) return playAudio(item);
    if (type == .file) return openWith(item);
    if (viewing) return;
    final request = audioRequest;
    viewing = true;
    final kind = type;
    try {
      if (await local(item) == null ||
          !mounted ||
          locked ||
          request != audioRequest ||
          type != kind) {
        return;
      }
      if (kind == .video) pauseAudio();
      final diary = await Navigator.of(context, rootNavigator: true)
          .push<String>(
            MPageRoute(
              builder: (context) =>
                  _Viewer(host: this, type: kind, initial: item),
            ),
          );
      if (!mounted) return;
      if (diary != null) {
        widget.openDiary(diary);
      } else {
        focus.requestFocus();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || type != kind) return;
          grid.currentState?.reveal(
            items.indexWhere((i) => i.id == current[kind]),
          );
        });
      }
    } finally {
      viewing = false;
    }
  }

  List<MMenuEntry<void>> menu(MediaItem item, {required bool ready}) {
    final t = context.l10n;
    MMenuEntry<void> action(String label, IconData icon, VoidCallback run) =>
        MMenuEntry(value: null, label: label, icon: icon, onSelected: run);
    if (multi) {
      return [
        if (!checking && checked.isNotEmpty)
          action(t.media.exportFolder, LucideIcons.download, exportMany),
        action(t.common.cancel, LucideIcons.x, () => changeSelection(false)),
      ];
    }
    return [
      if (ready) ...[
        if (type == .image) ...[
          action(t.media.view, LucideIcons.expand, () => openItem(item)),
          action(t.media.copyImage, LucideIcons.copy, () => copy(item)),
        ],
        if (type == .video)
          action(t.media.playVideo, LucideIcons.play, () => openItem(item)),
        if (type == .audio)
          action(
            audio?.path == AppFiles.getRealPath('audio', item.fileName) &&
                    audio!.progress.value.playing
                ? t.ui.pause
                : t.ui.play,
            LucideIcons.music,
            () => playAudio(item),
          ),
        action(
          t.media.openWith,
          LucideIcons.externalLink,
          () => openWith(item),
        ),
        action(t.media.exportOne, LucideIcons.download, () => exportOne(item)),
      ] else
        action(t.media.checkAgain, LucideIcons.refreshCw, () => recheck(item)),
      if (!type.visual)
        action(t.media.rename, LucideIcons.pencil, () => rename(item)),
      const MMenuDivider(),
      action(
        t.diary.graphOpenDiary,
        LucideIcons.bookOpen,
        () => widget.openDiary(item.diaryId),
      ),
      if (ready)
        action(
          t.media.select,
          LucideIcons.listChecks,
          () => select(item, toggle: true),
        ),
    ];
  }
}
