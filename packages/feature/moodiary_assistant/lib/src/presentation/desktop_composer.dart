part of 'assistant_page.dart';

extension _DesktopComposer on _DesktopChatState {
  Widget _canvas() {
    final empty = _session == null && _chat.items.isEmpty;
    final banner = _statusBanner(context.l10n);
    return LayoutBuilder(
      builder: (context, box) {
        final composer = Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            children: [
              if (empty) _greeting(),
              if (_approval case final request?)
                ToolApprovalCard(
                  request: request,
                  preview: _approvalPreview,
                  onApprove: () => _resolveApproval(true),
                  onSkip: () => _resolveApproval(false),
                ),
              _bar(),
              const SizedBox(height: 4),
              _editor(),
            ],
          ),
        );
        return Column(
          mainAxisAlignment: .center,
          children: [
            if (banner != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: banner,
              ),
            if (!empty) Expanded(child: _buildChat()),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: math.max(
                  0,
                  box.maxHeight - (banner == null ? 0 : 88) - (empty ? 0 : 60),
                ),
              ),
              child: SingleChildScrollView(reverse: true, child: composer),
            ),
          ],
        );
      },
    );
  }

  Widget _greeting() {
    final a = context.l10n.assistant;
    final type = context.theme.typography;
    final hour = DateTime.now().hour;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: .start,
        spacing: 6,
        children: [
          Text(
            hour < 5 || hour >= 18
                ? a.emptyGreetingEvening
                : hour < 11
                ? a.emptyGreetingMorning
                : a.emptyGreetingAfternoon,
            style: type.titleLarge.emphasized.text,
          ),
          Text(a.emptySubtitle, style: type.bodyMedium.textMuted),
        ],
      ),
    );
  }

  Widget _bar() {
    final t = context.l10n;
    final theme = context.theme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final showHint = !_sending && constraints.maxWidth >= 580;
        return Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: MAttachedPopover(
                      controller: _picker,
                      width: 404,
                      builder: (context) {
                        final presets = ref.read(llmPresetRepositoryProvider);
                        return DesktopChatModelPicker(
                          groups: _groups,
                          providerId: _provider?.id ?? '',
                          modelId: _modelId,
                          level: _reasoningLevel,
                          catalogUpdatedAt: presets.cachedAt,
                          onDownloadCatalog: () async {
                            await presets.refresh();
                            return mounted
                                ? _providerGroups()
                                : <ProviderModels>[];
                          },
                          onManageProviders: () {
                            _picker.hide();
                            _providersPage();
                          },
                          onFillKey: (p) {
                            _picker.hide();
                            _fillKey(p.id);
                          },
                          onChoice: (choice, close) async {
                            if (_sending) return false;
                            if (close) {
                              _picker.hide();
                              _inputFocusNode.requestFocus();
                            }
                            return _applyModel(choice);
                          },
                        );
                      },
                      child: _buildModelChip(t),
                    ),
                  ),
                  Flexible(
                    child: Builder(
                      builder: (anchor) => MInkWell(
                        enabled: !_sending,
                        backgroundColor: _sessionPermission != null
                            ? theme.colors.fill
                            : MColors.transparent,
                        borderRadius: BorderRadius.circular(
                          MuiRadius.forHeight(28),
                        ),
                        onTap: _sending ? null : () => _pickPermission(anchor),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: .min,
                            spacing: 5,
                            children: [
                              Icon(
                                LucideIcons.shieldCheck,
                                size: 14,
                                color: theme.colors.textMuted,
                              ),
                              Flexible(
                                child: Text(
                                  permissionModeLabel(t, _permissionMode),
                                  style: theme.typography.bodySmall.textMuted,
                                  maxLines: 1,
                                  overflow: .ellipsis,
                                ),
                              ),
                              if (!_sending)
                                Icon(
                                  LucideIcons.chevronDown,
                                  size: 12,
                                  color: theme.colors.textMuted,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_sending || showHint) ...[
              if (_sending)
                MButton(
                  label: t.assistant.stop,
                  variant: .tonal,
                  size: .sm,
                  icon: const Icon(LucideIcons.square, size: 10),
                  onPressed: _stop,
                )
              else
                Text(
                  t.assistant.sendHint,
                  style: theme.typography.labelSmall.textMuted,
                ),
            ],
          ],
        );
      },
    );
  }

  void _send() {
    _picker.hide();
    unawaited(_submit(_inputController.text));
  }

  Widget _editor() {
    final a = context.l10n.assistant;
    final enabled = !_sending || _approval != null;
    final attached = _citedDiaryId != null || _pendingImageName != null;
    final field = MField(
      groupId: _picker,
      controller: _inputController,
      focusNode: _inputFocusNode,
      enabled: enabled,
      autofocus: widget.host.active,
      variant: .plain,
      maxLines: 8,
      minHeight: 32,
      showClear: false,
      submitOnEnter: true,
      onSubmitted: (_) => _send(),
      hintText: a.inputHint,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    );
    final editor = MSurface.floating(
      radius: context.theme.containerRadius(.modal),
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: .stretch,
        mainAxisSize: .min,
        children: [
          if (attached) ...[
            Row(
              children: [
                if (_citedDiaryId case final id?)
                  Flexible(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 254),
                      child: DiaryCitations(
                        ids: [id],
                        raised: true,
                        onRemove: _removeCitation,
                      ),
                    ),
                  ),
                if (_pendingImageName case final name?)
                  _ComposerImagePreview(
                    imageName: name,
                    onRemove: _removePendingImage,
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: field,
            ),
          ],
          Row(
            crossAxisAlignment: .end,
            children: [
              MIconButton(
                icon: const Icon(LucideIcons.image, size: 16),
                tooltip: a.toolSendImage,
                onPressed: !_sending && _canSendImage ? _pickImage : null,
              ),
              if (attached) const Spacer() else Expanded(child: field),
              ValueListenableBuilder(
                valueListenable: _inputController,
                builder: (_, value, _) {
                  final sendable =
                      enabled &&
                      (value.text.trim().isNotEmpty ||
                          _pendingImageName != null);
                  return MCircleButton(
                    size: 30,
                    icon: const Icon(LucideIcons.arrowUp, size: 16),
                    tooltip: a.send,
                    tone: sendable ? .filled : .tonal,
                    onPressed: sendable ? _send : null,
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
    final target =
        widget.host.imageDropRegion?.call(
          editor,
          _acceptImages ? _attachFiles : null,
        ) ??
        editor;
    return Actions(
      actions: {
        if (_acceptImages && widget.host.pasteImage != null)
          PasteTextIntent: CallbackAction<PasteTextIntent>(onInvoke: _paste),
      },
      child: target,
    );
  }
}
