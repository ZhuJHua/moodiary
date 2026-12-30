import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:moodiary_files/moodiary_files.dart';

class MobileSystemPhoto extends PhotoAsset {
  MobileSystemPhoto(this.file, {required super.isVideo})
    : super(
        id: file.path,
        width: 0,
        height: 0,
        createdMs: 0,
        modifiedMs: 0,
        durationMs: 0,
        isFavourite: false,
        isLocal: true,
        mime: file.mimeType,
      );
  final XFile file;
}

abstract interface class MobilePhotoCamera {
  Future<List<MobileSystemPhoto>> pickSystem(PhotoKind kind, int limit);
  Future<PhotoAsset?> capture({required bool video});
  Future<PhotoAsset?> recover();
}

class MobilePhotoSelection extends ChangeNotifier {
  MobilePhotoSelection({this.limit = 9, this.kind = PhotoKind.all})
    : assert(limit > 0);
  final int limit;
  final PhotoKind kind;
  final _selected = <String, PhotoAsset>{};
  List<PhotoAsset> get items => List.unmodifiable(_selected.values);
  int get count => _selected.length;
  int order(String id) {
    var i = 0;
    for (final key in _selected.keys) {
      i++;
      if (key == id) return i;
    }
    return 0;
  }

  bool allows(PhotoAsset asset) =>
      kind == .all || asset.isVideo == (kind == .video);
  void clear() {
    _selected.clear();
    notifyListeners();
  }

  bool pick(PhotoAsset asset) {
    if (limit == 1 && allows(asset)) _selected.clear();
    return toggle(asset);
  }

  bool toggle(PhotoAsset asset) {
    if (!allows(asset)) return false;
    if (_selected.remove(asset.id) == null) {
      if (count >= limit) return false;
      _selected[asset.id] = asset;
    }
    notifyListeners();
    return true;
  }

  bool add(Iterable<PhotoAsset> assets) {
    var complete = true;
    for (final a in assets) {
      if (!allows(a) || _selected.containsKey(a.id)) continue;
      if (count == limit) {
        complete = false;
        break;
      }
      _selected[a.id] = a;
    }
    notifyListeners();
    return complete;
  }

  void _forget(Set<String> ids) {
    _selected.removeWhere((id, _) => ids.contains(id));
    notifyListeners();
  }
}

class MobilePhotoSource extends ChangeNotifier {
  MobilePhotoSource(
    this.library, {
    this.camera,
    PhotoKind kind = PhotoKind.all,
    int limit = 9,
  }) : selection = MobilePhotoSelection(kind: kind, limit: limit);

  final PhotoLibrary library;
  final MobilePhotoCamera? camera;
  int visibleCount = 0;
  final MobilePhotoSelection selection;
  PhotoAccess? access;
  bool get readable => access == .full || access == .limited;
  PhotoAlbum? album;
  List<PhotoAsset> recent = [];
  List<PhotoAsset> assets = [];
  final _seen = <String>{};
  bool failed = false;
  bool _open = false;
  bool _loading = false;
  int _generation = 0;
  int _offset = 0;
  bool hasMore = false;
  static const _size = 160;
  StreamSubscription<PhotoChange>? _changes;
  Timer? _debounce;
  bool _disposed = false;

  Future<void> start({bool albumOpen = false}) async {
    _open = albumOpen;
    _changes ??= library.changes.listen(
      (_) {
        if (!_open && !_active) return;
        _debounce?.cancel();
        _debounce = Timer(
          const Duration(milliseconds: 150),
          () => unawaited(refresh()),
        );
      },
      onError: (Object e) {
        failed = true;
        notifyListeners();
      },
    );
    _active = true;
    await refresh();
  }

  bool _active = false;

  // Keep the outgoing grid and badge order stable while the live source resets.
  MobilePhotoSource snapshot() =>
      MobilePhotoSource(
          library,
          camera: camera,
          kind: selection.kind,
          limit: selection.limit,
        )
        ..assets = assets
        ..access = access
        ..album = album
        ..hasMore = hasMore
        .._loading = true
        ..failed = failed
        ..visibleCount = visibleCount
        ..selection.add(selection.items);

  // The last photos stay: the closing panel still shows them, and the next
  // [start] replaces them without a spinner in between.
  void leave() {
    _active = false;
    _generation++;
    _debounce?.cancel();
    selection.clear();
    closeAlbum();
    if (assets.length > _size) assets = assets.sublist(0, _size);
    hasMore = true;
  }

  Future<void> manage() async {
    try {
      switch (access) {
        case .limited:
          await library.presentLimitedPicker();
        case .deniedForever || .restricted:
          await library.openSettings();
        default:
          await library.request();
      }
      if (!_disposed && _active) await refresh();
    } catch (_) {
      if (!_disposed) {
        failed = true;
        notifyListeners();
      }
    }
  }

  Future<void> refresh() async {
    if (_disposed || !_active) return;
    final generation = ++_generation;
    _loading = true;
    failed = false;
    try {
      final permission = await library.access();
      if (generation != _generation) return;
      access = permission;
      if (!readable) {
        recent = [];
        assets = [];
        selection.clear();
        hasMore = false;
        return;
      }
      final page = await library.page(kind: selection.kind, limit: 60);
      if (generation != _generation) return;
      recent = page;
      final check = {for (final a in selection.items) a.id: a};
      for (final a in page) {
        check.remove(a.id);
      }
      // An album or the first page cannot prove an older selection was deleted.
      for (final a in check.values) {
        // PhotoKit date predicates exclude assets with a nil creation date.
        if (a.createdMs == 0) continue;
        final from = DateTime.fromMillisecondsSinceEpoch(a.createdMs);
        var offset = 0;
        while (true) {
          final matches = await library.page(
            kind: selection.kind,
            from: from,
            until: from.add(const Duration(milliseconds: 1)),
            offset: offset,
            limit: _size,
          );
          if (generation != _generation) return;
          if (matches.any((b) => b.id == a.id)) break;
          if (matches.length < _size) {
            selection._forget({a.id});
            break;
          }
          offset += matches.length;
        }
      }
      if (_open) await _reload(album, preserve: true);
    } catch (_) {
      if (generation == _generation) failed = true;
    } finally {
      if (generation == _generation) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> openAlbum([PhotoAlbum? value]) async {
    if (_disposed) return;
    _open = true;
    final next = value?.isRecents == true ? null : value;
    // A refresh reloads the open album in place.
    if (access == null ||
        (next == null && album == null && assets.isNotEmpty)) {
      await refresh();
      return;
    }
    await _reload(next, preserve: false);
  }

  Future<void> _reload(PhotoAlbum? value, {required bool preserve}) async {
    album = value;
    _generation++;
    _loading = true;
    failed = false;
    _offset = 0;
    hasMore = readable;
    _seen.clear();
    if (!preserve) {
      assets = [];
      notifyListeners();
    }
    if (access == .limited) {
      final generation = _generation;
      try {
        final albums = await library.albums(kind: selection.kind);
        if (generation != _generation) return;
        visibleCount =
            albums.where((a) => a.isRecents).firstOrNull?.count ??
            recent.length;
      } on PhotoException {
        if (generation != _generation) return;
        // A missing count must not hide the allowed photos.
        visibleCount = recent.length;
      }
    }
    _loading = false;
    await _load(replacing: true);
  }

  void closeAlbum() {
    _open = false;
    if (album != null) assets = [];
    album = null;
  }

  Future<void> loadMore() => _load(replacing: false);

  Future<void> _load({required bool replacing}) async {
    if (_disposed || _loading || !hasMore || failed) return;
    // Publish a changed library atomically, keeping the grid and preview mounted.
    final result = replacing ? <PhotoAsset>[] : assets;
    final target = replacing ? assets.length : assets.length + 1;
    final generation = _generation;
    _loading = true;
    try {
      do {
        final page = await library.page(
          album: album?.id,
          kind: selection.kind,
          offset: _offset,
          limit: _size,
        );
        if (generation != _generation) return;
        _offset += page.length;
        result.addAll(page.where((a) => _seen.add(a.id)));
        hasMore = page.length == _size;
      } while (hasMore && result.length < target);
      assets = result;
    } catch (_) {
      if (generation == _generation) failed = true;
    } finally {
      if (generation == _generation) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _debounce?.cancel();
    unawaited(_changes?.cancel());
    selection.dispose();
    super.dispose();
  }
}
