import 'dart:async';
import 'dart:io';

import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:dismissible_page/dismissible_page.dart';
import 'package:fast_image/fast_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_i18n/moodiary_i18n.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_utils/moodiary_utils.dart';
import 'package:mui/mui.dart';
import 'package:path/path.dart' as p;
import 'package:photo_view/photo_view.dart';

ImageProvider _previewProvider(
  String image,
  FastImageTier? tier,
  ImageProvider Function(String, FastImageTier?)? builder,
) {
  if (isNetworkMedia(image)) {
    return builder?.call(image, null) ?? CachedNetworkImageProvider(image);
  }
  final full = FastImage(image);
  final cached = PaintingBinding.instance.imageCache.statusForKey(full);
  final previewTier =
      tier ?? (cached.live || cached.keepAlive ? null : FastImageTier.m);
  return builder?.call(image, previewTier) ??
      FastImage(image, tier: previewTier);
}

class _ImageBrowserPreparation extends ChangeNotifier {
  _ImageBrowserPreparation({
    required this.image,
    required this.provider,
    required ImageConfiguration configuration,
    required Future<FastTileSource?> Function(String) regionResolver,
  }) {
    region = _resolve(regionResolver);
    final decoded = Completer<void>();
    ready = Future.wait<void>([decoded.future, region.then((_) {})])
        .then<void>((_) {});
    _listener = ImageStreamListener(
      (info, _) {
        if (_disposed || frame != null) {
          info.dispose();
          return;
        }
        frame = info;
        if (!decoded.isCompleted) decoded.complete();
        notifyListeners();
      },
      onError: (Object error, StackTrace? stack) {
        if (!decoded.isCompleted) decoded.complete();
      },
    );
    try {
      _stream = provider.resolve(configuration)..addListener(_listener);
    } catch (_) {
      if (!decoded.isCompleted) decoded.complete();
    }
  }

  final String image;
  final ImageProvider provider;
  late final Future<FastTileSource?> region;
  late final Future<void> ready;
  late final ImageStreamListener _listener;
  ImageStream? _stream;
  ImageInfo? frame;
  bool _disposed = false;

  Future<FastTileSource?> _resolve(
    Future<FastTileSource?> Function(String) resolver,
  ) async {
    if (isNetworkMedia(image)) return null;
    try {
      return await resolver(image);
    } catch (error) {
      logger.d('probe failed: $image ($error)');
      return null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _stream?.removeListener(_listener);
    frame?.dispose();
    super.dispose();
  }
}

class _ImageBrowserRoute extends PageRouteBuilder<void> {
  _ImageBrowserRoute({
    required this.preparation,
    required MImageBrowser browser,
  }) : super(
         opaque: false,
         fullscreenDialog: true,
         // Lets Esc close the viewer.
         barrierDismissible: true,
         transitionDuration: const Duration(milliseconds: 250),
         reverseTransitionDuration: const Duration(milliseconds: 250),
         pageBuilder: (_, _, _) => browser,
         transitionsBuilder: (_, animation, _, child) => Listener(
           behavior: HitTestBehavior.opaque,
           child: FadeTransition(opacity: animation, child: child),
         ),
       );

  final _ImageBrowserPreparation preparation;

  @override
  Simulation? createSimulation({required bool forward}) => forward
      ? _ImageBrowserPushSimulation(
          WidgetsBinding.instance.disableAnimations
              ? transitionDuration * .05
              : transitionDuration,
        )
      : null;

  @override
  void dispose() {
    preparation.dispose();
    super.dispose();
  }
}

class _ImageBrowserPushSimulation extends Simulation {
  _ImageBrowserPushSimulation(Duration duration)
    : _seconds = duration.inMicroseconds / Duration.microsecondsPerSecond {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _painted = true);
    });
  }

  final double _seconds;
  bool _painted = false;
  double? _startedAt;

  @override
  double x(double time) {
    if (!_painted) return 0;
    _startedAt ??= time;
    return ((time - _startedAt!) / _seconds).clamp(0, 1);
  }

  @override
  double dx(double time) => _painted ? 1 / _seconds : 0;

  @override
  bool isDone(double time) => x(time) >= 1;
}

class MImageBrowser extends ConsumerStatefulWidget {
  final List<String> images;
  final int initialIndex;
  final String? heroPrefix;
  final List<Object>? heroTags;

  final FastImageTier? placeholderTier;

  @visibleForTesting
  final Future<FastTileSource?> Function(String)? regionResolver;

  @visibleForTesting
  final ImageProvider Function(String, FastImageTier?)? imageProviderBuilder;

  const MImageBrowser({
    super.key,
    required this.images,
    this.initialIndex = 0,
    this.heroPrefix,
    this.heroTags,
    this.placeholderTier,
    this.regionResolver,
    this.imageProviderBuilder,
  }) : assert(heroPrefix == null || heroTags == null);

  static bool _opening = false;

  static Future<void> show(
    BuildContext context, {
    required List<String> images,
    int initialIndex = 0,
    String? heroPrefix,
    List<Object>? heroTags,
    FastImageTier? placeholderTier,
    @visibleForTesting Future<FastTileSource?> Function(String)? regionResolver,
    @visibleForTesting
    ImageProvider Function(String, FastImageTier?)? imageProviderBuilder,
  }) async {
    if (_opening) return;
    final image = images[initialIndex];
    final preparation = _ImageBrowserPreparation(
      image: image,
      provider: _previewProvider(image, placeholderTier, imageProviderBuilder),
      configuration: createLocalImageConfiguration(context),
      regionResolver: regionResolver ?? FastTileSource.resolve,
    );
    _opening = true;
    await preparation.ready.timeout(
      const Duration(milliseconds: 150),
      onTimeout: () {},
    );
    _opening = false;
    if (!context.mounted || ModalRoute.of(context)?.isCurrent == false) {
      preparation.dispose();
      return;
    }
    await Navigator.of(context, rootNavigator: true).push<void>(
      _ImageBrowserRoute(
        preparation: preparation,
        browser: MImageBrowser(
          images: images,
          initialIndex: initialIndex,
          heroPrefix: heroPrefix,
          heroTags: heroTags,
          placeholderTier: placeholderTier,
          regionResolver: regionResolver,
          imageProviderBuilder: imageProviderBuilder,
        ),
      ),
    );
  }

  @override
  ConsumerState<MImageBrowser> createState() => _MImageBrowserState();
}

class _MImageBrowserState extends ConsumerState<MImageBrowser> {
  late final PageController _pageController = PageController(
    initialPage: widget.initialIndex,
  );
  late int _current = widget.initialIndex;

  double _chrome = 1.0;
  bool _saving = false;

  final _zoomedPages = <int>{};

  bool get _zoomed => _zoomedPages.contains(_current);

  final _regions = <String, FastTileSource?>{};

  final _probing = <String>{};

  _ImageBrowserPreparation? _preparation;
  Animation<double>? _routeAnimation;
  bool _interactive = false;
  bool _closing = false;
  bool _ownsPreparation = false;

  ImageProvider _providerOf(String image) =>
      widget.imageProviderBuilder?.call(image, null) ??
      (isNetworkMedia(image)
          ? CachedNetworkImageProvider(image)
          : FastImage(image) as ImageProvider);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (_routeAnimation != route?.animation) {
      _routeAnimation?.removeStatusListener(_routeChanged);
      _routeAnimation = route?.animation;
      _routeAnimation?.addStatusListener(_routeChanged);
    }
    if (route is _ImageBrowserRoute) _preparation = route.preparation;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _closing) return;
      if (_preparation == null) {
        _ownsPreparation = true;
        _preparation = _ImageBrowserPreparation(
          image: widget.images[_current],
          provider: _previewProvider(
            widget.images[_current],
            widget.placeholderTier,
            widget.imageProviderBuilder,
          ),
          configuration: createLocalImageConfiguration(context),
          regionResolver: widget.regionResolver ?? FastTileSource.resolve,
        );
        setState(() {});
      }
      if (_routeAnimation == null || _routeAnimation!.isCompleted) {
        _activate();
      }
    });
  }

  void _routeChanged(AnimationStatus status) {
    if (status == .completed) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _activate());
    }
  }

  void _activate() {
    if (!mounted || _interactive || _closing) return;
    setState(() => _interactive = true);
    unawaited(_probe(widget.images[_current]));
  }

  void _dismiss() {
    if (!mounted || _closing) return;
    final route = ModalRoute.of(context);
    if (route?.isCurrent == false) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _routeAnimation?.removeStatusListener(_routeChanged);
    if (_ownsPreparation) _preparation?.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _probe(String image) async {
    if (isNetworkMedia(image) ||
        _regions.containsKey(image) ||
        _probing.contains(image)) {
      return;
    }
    _probing.add(image);
    try {
      final preparation = _preparation;
      final source = await (preparation?.image == image
          ? preparation!.region
          : (widget.regionResolver ?? FastTileSource.resolve)(image));
      if (!mounted) return;
      setState(() => _regions[image] = source);
    } catch (e) {
      logger.d('probe failed: $image ($e)');
      if (mounted) setState(() => _regions[image] = null);
    } finally {
      _probing.remove(image);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        DismissiblePage(
          onDismissed: _dismiss,
          onDragUpdate: (details) => setState(() => _chrome = details.opacity),
          direction: .vertical,
          background: DismissiblePageBackground.fadeOut(
            MColors.black,
            startOpacity: 0.9,
          ),
          gesture: const DismissiblePageGesture(
            dismissThresholds: {
              DismissiblePageSide.up: 0.12,
              DismissiblePageSide.down: 0.12,
            },
          ),
          transform: const DismissiblePageTransform(
            minScale: 0.2,
            dragSensitivity: 0.8,
            maxTransformValue: 0.6,
          ),
          child: _buildGallery(),
        ),
        Positioned(
          top: topPadding + 8,
          left: 8,
          child: Opacity(
            opacity: _chrome,
            child: MIconButton(
              tone: .overlay,
              shape: .circle,
              tooltip: context.muiL10n.close,
              icon: const Icon(LucideIcons.x),
              onPressed: _dismiss,
            ),
          ),
        ),
        if (widget.images.length > 1)
          Positioned(
            top: topPadding + 16,
            right: 16,
            child: Opacity(
              opacity: _chrome,
              child: DecoratedBox(
                decoration: MuiShape.decoration(
                  color: MColors.black38,
                  borderRadius: BorderRadius.circular(context.theme.radii.md),
                ),
                child: Padding(
                  padding: const .symmetric(horizontal: 10, vertical: 4),
                  child: Text(
                    '${_current + 1} / ${widget.images.length}',
                    style: const TextStyle(color: MColors.white, fontSize: 13),
                  ),
                ),
              ),
            ),
          ),
        Positioned(
          left: 24,
          right: 24,
          bottom: 24,
          child: SafeArea(
            top: false,
            child: Opacity(
              opacity: _chrome,
              child: Row(
                mainAxisAlignment: .spaceBetween,
                children: [
                  MergeSemantics(
                    child: Semantics(
                      button: true,
                      label: context.l10n.ui.imageBrowserInfo,
                      child: MIconButton(
                        tone: .overlay,
                        shape: .circle,
                        icon: const Icon(LucideIcons.info),
                        onPressed: _showInfo,
                        onLongPress: () =>
                            FastTileImageView.debugOverlay.value =
                                !FastTileImageView.debugOverlay.value,
                      ),
                    ),
                  ),
                  MIconButton(
                    tone: .overlay,
                    shape: .circle,
                    tooltip: context.l10n.ui.imageBrowserSave,
                    icon: const Icon(LucideIcons.imageDown),
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGallery() {
    assert(
      widget.heroTags == null ||
          widget.heroTags!.length == widget.images.length,
    );
    final hero = widget.heroPrefix != null || widget.heroTags != null;
    assert(
      widget.heroTags == null ||
          widget.heroTags!.toSet().length == widget.heroTags!.length,
      'Gallery Hero tags must be unique',
    );
    final Widget gallery;
    if (!_interactive || widget.images.length == 1) {
      gallery = _buildPage(_current, hero: hero);
    } else {
      gallery = PageView.builder(
        controller: _pageController,
        physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
        onPageChanged: (index) {
          setState(() => _current = index);
          unawaited(_probe(widget.images[index]));
        },
        itemCount: widget.images.length,
        itemBuilder: (context, index) => HeroMode(
          enabled: hero && index == _current,
          child: _buildPage(index, hero: hero),
        ),
      );
    }
    return PhotoViewGestureDetectorScope(axis: .vertical, child: gallery);
  }

  Widget _buildPage(int index, {required bool hero}) {
    final image = widget.images[index];
    final placeholder = _interactive ? _placeholderOf(image) : null;
    final local = !isNetworkMedia(image);
    final region = _regions[image];
    final Widget page;
    if (!_interactive) {
      final preparation = _preparation;
      // No tap to close yet: the second click of a double click lands here.
      page = preparation == null || preparation.image != image
          ? const SizedBox.expand()
          : AnimatedBuilder(
              animation: preparation,
              builder: (context, _) => RawImage(
                image: preparation.frame?.image,
                scale: preparation.frame?.scale ?? 1,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                width: double.infinity,
                height: double.infinity,
              ),
            );
    } else if (region != null) {
      page = FastTileImageViewer(
        path: image,
        decodePath: region.decodePath,
        imageSize: region.size,
        overview: placeholder ?? FastImage(image, tier: .m),
        active: index == _current,
        onScaleState: (state) => _onScaleState(index, state),
        onTap: _dismiss,
      );
    } else if (local && (_probing.contains(image) || index != _current)) {
      page = PhotoView(
        imageProvider: placeholder ?? FastImage(image, tier: .m),
        backgroundDecoration: const BoxDecoration(color: MColors.transparent),
        initialScale: PhotoViewComputedScale.contained,
        minScale: PhotoViewComputedScale.contained,
        maxScale: PhotoViewComputedScale.contained,
        onTapUp: (_, _, _) => _dismiss(),
        loadingBuilder: (_, _) => const Center(
          child: MSpinner(size: MSpinner.lg, color: MColors.white),
        ),
        errorBuilder: (_, _, _) => const Center(
          child: Icon(LucideIcons.imageOff, color: MColors.white54, size: 48),
        ),
      );
    } else {
      page = PhotoView(
        imageProvider: _providerOf(image),
        backgroundDecoration: const BoxDecoration(color: MColors.transparent),
        initialScale: PhotoViewComputedScale.contained,
        minScale: PhotoViewComputedScale.contained,
        maxScale: PhotoViewComputedScale.covered * 3,
        scaleStateChangedCallback: (state) => _onScaleState(index, state),
        onTapUp: (_, _, _) => _dismiss(),
        loadingBuilder: (_, _) => placeholder != null
            ? Image(
                image: placeholder,
                fit: .contain,
                width: .infinity,
                height: .infinity,
              )
            : const Center(
                child: MSpinner(size: MSpinner.lg, color: MColors.white),
              ),
        errorBuilder: (_, _, _) => const Center(
          child: Icon(LucideIcons.imageOff, color: MColors.white54, size: 48),
        ),
      );
    }
    if (!hero) return page;
    return Hero(
      tag: widget.heroTags != null
          ? widget.heroTags![index]
          : '${widget.heroPrefix}-$image',
      child: page,
    );
  }

  void _onScaleState(int index, PhotoViewScaleState state) {
    final zoomed = state != .initial;
    if (zoomed == _zoomedPages.contains(index)) return;
    setState(() {
      if (zoomed) {
        _zoomedPages.add(index);
      } else {
        _zoomedPages.remove(index);
      }
    });
  }

  ImageProvider? _placeholderOf(String image) {
    final tier = widget.placeholderTier;
    if (tier == null || isNetworkMedia(image)) {
      return _preparation?.image == image ? _preparation!.provider : null;
    }
    return widget.imageProviderBuilder?.call(image, tier) ??
        FastImage(image, tier: tier);
  }

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    final l10n = context.l10n;
    final image = widget.images[_current];
    var path = image;
    String? tempPath;
    try {
      if (isNetworkMedia(image)) {
        final task = MBlockingTask.run(
          context,
          label: context.muiL10n.toastLoading,
        );
        try {
          final resp = await ref
              .read(httpClientProvider)
              .requestBytes(.get, image, silent: true);
          final bytes = resp.data;
          if (bytes == null || bytes.isEmpty) {
            throw const FormatException('empty body');
          }
          tempPath = AppFiles.getCachePath('save-${uuidV7()}${_extOf(image)}');
          await File(tempPath).writeAsBytes(bytes);
          path = tempPath;
        } finally {
          await task.done();
        }
      }
      final ok = await MediaManager.saveToGallery(path: path, type: .image);
      ok
          ? toast.success(message: l10n.ui.imageBrowserSaved)
          : toast.error(message: l10n.ui.imageBrowserSaveFailed);
    } catch (_) {
      toast.error(message: l10n.ui.imageBrowserSaveFailed);
    } finally {
      if (tempPath != null) {
        try {
          await File(tempPath).delete();
        } catch (_) {}
      }
      _saving = false;
    }
  }

  static String _extOf(String url) {
    final ext = p.extension(Uri.tryParse(url)?.path ?? url);
    return ext.isEmpty ? '.jpg' : ext;
  }

  Future<void> _showInfo() async {
    final info = await _loadInfo(widget.images[_current]);
    if (!mounted) return;
    await MSheet.show<void>(
      context,
      builder: (sheetContext) => MSheetScaffold<void>(
        title: sheetContext.l10n.ui.imageBrowserInfo,
        icon: LucideIcons.info,
        actions: [MAction(label: sheetContext.l10n.common.ok, isPrimary: true)],
        child: _ImageInfoSheet(info: info),
      ),
    );
  }

  Future<_ImageInfoData> _loadInfo(String image) async {
    if (isNetworkMedia(image)) {
      String? resolution;
      try {
        final size = await MediaManager.getImageSize(_providerOf(image))
            .timeout(const Duration(seconds: 3));
        resolution = '${size.width.toInt()} × ${size.height.toInt()}';
      } catch (_) {}
      return _ImageInfoData(url: image, resolution: resolution);
    }

    final file = File(image);
    int? length;
    DateTime? modified;
    try {
      length = await file.length();
      modified = await file.lastModified();
    } catch (_) {}

    String? resolution;
    String? decode;
    try {
      final probe = await FastImageCodec.probe(filePath: image);
      resolution = '${probe.width} × ${probe.height}';
      final region = _regions[image];
      decode = region != null
          ? (region.decodePath == image
                ? l10n.ui.imageBrowserDecodeTiled
                : l10n.ui.imageBrowserDecodeTiledBaseline)
          : probe.format == FastImageFormat.jpeg && probe.progressive
          ? l10n.ui.imageBrowserDecodeWholeProgressive
          : l10n.ui.imageBrowserDecodeWhole;
    } catch (_) {}

    final unit = length == null ? null : AppFiles.bytesToUnits(length);
    final ext = p.extension(image).replaceFirst('.', '').toUpperCase();
    return _ImageInfoData(
      name: p.basename(image),
      resolution: resolution,
      size: unit == null ? null : '${unit['size']} ${unit['unit']}',
      format: ext.isEmpty ? null : ext,
      decode: decode,
      modified: modified,
    );
  }
}

class _ImageInfoData {
  final String? name;
  final String? url;
  final String? resolution;
  final String? size;
  final String? format;
  final String? decode;
  final DateTime? modified;

  const _ImageInfoData({
    this.name,
    this.url,
    this.resolution,
    this.size,
    this.format,
    this.decode,
    this.modified,
  });
}

class _ImageInfoSheet extends StatelessWidget {
  final _ImageInfoData info;

  const _ImageInfoSheet({required this.info});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rows = <(String, String)>[
      if (info.name != null) (l10n.common.fileName, info.name!),
      if (info.url != null) (l10n.ui.imageBrowserInfoUrl, info.url!),
      if (info.resolution != null)
        (l10n.ui.imageBrowserInfoResolution, info.resolution!),
      if (info.size != null) (l10n.ui.imageBrowserInfoSize, info.size!),
      if (info.format != null) (l10n.ui.imageBrowserInfoFormat, info.format!),
      if (info.decode != null) (l10n.ui.imageBrowserInfoDecode, info.decode!),
      if (info.modified != null)
        (
          l10n.ui.imageBrowserInfoModified,
          TimeFormat.fullDateTime(info.modified!),
        ),
    ];
    return Column(
      mainAxisSize: .min,
      crossAxisAlignment: .start,
      children: [
        for (final (label, value) in rows)
          Padding(
            padding: const .symmetric(vertical: 5),
            child: Row(
              crossAxisAlignment: .start,
              children: [
                SizedBox(
                  width: 76,
                  child: Text(
                    label,
                    style: context.theme.typography.bodyMedium.textMuted,
                  ),
                ),
                Expanded(
                  child: Text(
                    value,
                    style: context.theme.typography.bodyMedium.text,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
