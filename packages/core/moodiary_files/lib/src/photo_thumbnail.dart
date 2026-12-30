import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'photo_library.dart';

@immutable
class PhotoThumbnail extends ImageProvider<PhotoThumbnail> {
  PhotoThumbnail(
    this.library,
    PhotoAsset asset,
    int pixels, {
    this.exact = false,
  }) : id = asset.id,
       modifiedMs = asset.modifiedMs,
       size = min(
         pixels,
         max(asset.width, asset.height) > 0
             ? max(asset.width, asset.height)
             : pixels,
       );

  const PhotoThumbnail.cover(this.library, this.id)
    : modifiedMs = 0,
      size = 512,
      exact = false;

  final PhotoLibrary library;
  final String id;
  final int modifiedMs;
  final int size;
  final bool exact;

  @override
  Future<PhotoThumbnail> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    PhotoThumbnail key,
    ImageDecoderCallback decode,
  ) => _ThumbnailStream(key);

  @override
  bool operator ==(Object other) =>
      other is PhotoThumbnail &&
      identical(other.library, library) &&
      other.id == id &&
      other.modifiedMs == modifiedMs &&
      other.size == size &&
      other.exact == exact;
  @override
  int get hashCode => Object.hash(library, id, modifiedMs, size, exact);
}

class _ThumbnailStream extends ImageStreamCompleter {
  _ThumbnailStream(this.key) {
    unawaited(_load());
  }
  final PhotoThumbnail key;
  PhotoOperation<PhotoPixels>? _operation;
  int _listeners = 0;
  bool _finished = false;

  // Bound retained picker frames independently of the app's other image providers.
  static final _frames = <PhotoThumbnail, int>{};
  static int _bytes = 0;
  void _retain(int bytes) {
    _bytes -= _frames.remove(key) ?? 0;
    _frames[key] = bytes;
    _bytes += bytes;
    while (_bytes > 48 * 1024 * 1024 || _frames.length > 512) {
      final first = _frames.keys.first;
      _bytes -= _frames.remove(first)!;
      final cache = PaintingBinding.instance.imageCache;
      if (!cache.statusForKey(first).pending) {
        cache.evict(first, includeLive: false);
      }
    }
  }

  @override
  void addListener(ImageStreamListener listener) {
    _listeners++;
    super.addListener(listener);
    // A keepAlive handle may reattach the stream after TickerMode resumes.
    if (!_finished && _operation == null) unawaited(_load());
  }

  @override
  void removeListener(ImageStreamListener listener) {
    super.removeListener(listener);
    _listeners--;
    if (_operation == null || _listeners > 1) return;
    // ImageCache holds one pending listener. Let clear() finish removing it
    // before deciding whether the remaining listener is a tile or the cache.
    scheduleMicrotask(() {
      final operation = _operation;
      if (operation == null || _listeners > 1) return;
      final cache = PaintingBinding.instance.imageCache;
      if (_listeners == 1 && !cache.statusForKey(key).pending) return;
      _operation = null;
      if (_listeners == 1) cache.evict(key);
      unawaited(operation.cancel());
    });
  }

  Future<void> _load() async {
    PhotoOperation<PhotoPixels>? operation;
    try {
      operation = _operation = key.library.thumbnail(
        key.id,
        key.size,
        exact: key.exact,
      );
      final pixels = await operation.result;
      if (_operation != operation) return;
      final decoded = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        pixels.rgba,
        pixels.width,
        pixels.height,
        ui.PixelFormat.rgba8888,
        decoded.complete,
        rowBytes: pixels.rowBytes,
        allowUpscaling: false,
      );
      final image = await decoded.future;
      if (_operation != operation) {
        image.dispose();
        return;
      }
      _operation = null;
      _finished = true;
      final bytes = image.width * image.height * 4;
      setImage(ImageInfo(image: image));
      _retain(bytes);
    } catch (error, stack) {
      if (_operation != operation) return;
      _operation = null;
      _finished = true;
      PaintingBinding.instance.imageCache.evict(key);
      reportError(exception: error, stack: stack);
    }
  }
}
