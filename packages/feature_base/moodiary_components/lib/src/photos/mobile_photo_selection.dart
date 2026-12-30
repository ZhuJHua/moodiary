import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:moodiary_files/moodiary_files.dart';

class MobilePhotoSelection extends ChangeNotifier {
  MobilePhotoSelection({this.limit = 9, this.kind = PhotoKind.all});
  final int limit;
  final PhotoKind kind;
  final _selected = <String, PhotoAsset>{};
  List<PhotoAsset> get items => List.unmodifiable(_selected.values);
  int get count => _selected.length;
  int order(String id) => _selected.keys.toList().indexOf(id) + 1;

  void clear() {
    _selected.clear();
    notifyListeners();
  }

  /// Toggles [asset]. Returns false when that would go over [limit].
  bool pick(PhotoAsset asset) {
    if (limit == 1) _selected.clear();
    if (_selected.remove(asset.id) == null) {
      if (count >= limit) return false;
      _selected[asset.id] = asset;
    }
    notifyListeners();
    return true;
  }
}

class MobilePhotoSource extends ChangeNotifier {
  MobilePhotoSource(
    this.library, {
    PhotoKind kind = PhotoKind.all,
    int limit = 9,
  }) : selection = MobilePhotoSelection(kind: kind, limit: limit);

  final PhotoLibrary library;
  final MobilePhotoSelection selection;
  PhotoAccess? access;
  bool get readable => access?.readable ?? false;
  PhotoAlbum? album;
  bool isOpen(PhotoAlbum other) =>
      album == null ? other.type == .recents : other.id == album!.id;
  List<PhotoAsset> recent = [];
  List<PhotoAsset> assets = [];
  bool failed = false;
  bool hasMore = true;
  bool _active = false;
  bool get active => _active;
  bool _open = false;
  bool _loading = false;
  int _generation = 0;
  static const _size = 160;
  StreamSubscription<void>? _changes;

  Future<void> start({bool albumOpen = false}) {
    _open = albumOpen;
    _active = true;
    _changes ??= library.changes.listen((_) => unawaited(refresh()));
    return refresh(ask: albumOpen);
  }

  // Keep the outgoing grid and badge order stable while the live source resets.
  MobilePhotoSource snapshot() =>
      MobilePhotoSource(library, kind: selection.kind, limit: selection.limit)
        ..assets = assets
        ..access = access
        ..album = album
        ..hasMore = hasMore
        ..failed = failed
        ..selection._selected.addAll(selection._selected);

  // Keeps the last photos for the closing panel, until the next [start]
  // replaces them.
  void leave() {
    _active = false;
    _generation++;
    selection.clear();
    closeAlbum();
    assets = assets.take(_size).toList();
  }

  Future<void> manage() async {
    switch (access) {
      case .limited:
        await library.presentLimitedPicker();
      case .deniedForever:
        await library.openSettings();
      default:
        await library.request();
    }
    await refresh();
  }

  /// Reloads in one step, so the grid and preview stay mounted.
  Future<void> refresh({bool ask = false}) => _load(() async {
    final next = ask ? await library.ensureAccess() : await library.access();
    if (!next.readable) {
      return () {
        access = next;
        recent = assets = [];
        selection.clear();
      };
    }
    final size = max(_size, assets.length);
    final page = _open ? await _page(0, size) : assets;
    final latest = _open && album == null
        ? page.take(60).toList()
        : await library.page(kind: selection.kind, limit: 60);
    return () {
      access = next;
      recent = latest;
      assets = page;
      if (_open) hasMore = page.length == size;
    };
  });

  Future<void> loadMore() async {
    if (_loading || !hasMore || failed) return;
    await _load(() async {
      final page = await _page(assets.length, _size);
      return () {
        assets = [...assets, ...page];
        hasMore = page.length == _size;
      };
    });
  }

  Future<List<PhotoAsset>> _page(int offset, int limit) => library.page(
    album: album?.id,
    kind: selection.kind,
    offset: offset,
    limit: limit,
  );

  // Only the latest load applies, with the changes [read] returns.
  Future<void> _load(Future<VoidCallback> Function() read) async {
    if (!_active) return;
    final generation = ++_generation;
    _loading = true;
    failed = false;
    VoidCallback? apply;
    try {
      apply = await read();
    } catch (_) {}
    if (generation != _generation) return;
    _loading = false;
    failed = apply == null;
    apply?.call();
    notifyListeners();
  }

  Future<void> openAlbum([PhotoAlbum? value]) {
    _open = true;
    final next = value?.type == .recents ? null : value;
    if (next?.id != album?.id) {
      album = next;
      assets = [];
      hasMore = true;
      notifyListeners();
    }
    return refresh(ask: !readable);
  }

  void closeAlbum() {
    _open = false;
    if (album != null) assets = [];
    album = null;
    hasMore = true;
  }

  @override
  void dispose() {
    _active = false;
    _generation++;
    unawaited(_changes?.cancel());
    selection.dispose();
    super.dispose();
  }
}
