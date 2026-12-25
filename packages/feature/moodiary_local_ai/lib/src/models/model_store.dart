import 'dart:async';
import 'dart:convert';
import 'dart:io' hide HttpException;
import 'dart:isolate';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:moodiary_files/moodiary_files.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_native/moodiary_native.dart';
import 'package:moodiary_storage/moodiary_storage.dart';
import 'package:path/path.dart' as p;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'chat.dart';
import 'chat_generation.dart';
import 'inference.dart';
import 'inference_request.dart';
import 'llama_runtime.dart';
import 'local_models.dart';
import 'model_catalog.dart';

part 'model_store.g.dart';

@Riverpod(keepAlive: true)
ModelStore modelStore(Ref ref) {
  final models = ModelStore(
    root: AppFiles.getRealPath('model', 'catalog'),
    http: ref.watch(httpClientProvider),
    prepare: FileStagingApi().prepareDownloadDirectory,
  );
  ref.listen(physicalMemoryProvider, (_, memory) {
    models._memory = memory.value;
    models._refresh();
  }, fireImmediately: true);
  ref.onDispose(
    () => unawaited(
      models.close().catchError((Object e, StackTrace s) {
        logger.e('Model shutdown failed', error: e, stackTrace: s);
      }),
    ),
  );
  return models;
}

@Riverpod(keepAlive: true)
ModelStore? localModels(Ref ref) => ref.watch(localModelsSupportedProvider)
    ? ref.watch(modelStoreProvider)
    : null;

@Riverpod(keepAlive: true)
MlPort mlPort(Ref ref) {
  if (!KVStore.isInstalled || !ref.watch(localModelsSupportedProvider)) {
    return MlPort.unavailable;
  }
  return watchListenable(ref, ref.watch(modelStoreProvider).port);
}

typedef ModelImportResult = ({
  int imported,
  int existing,
  int failed,
  bool cancelled,
});

class ModelStore {
  ModelStore({
    required this.root,
    required this.http,
    required this.prepare,
    this._memory,
    this.tokenFactory = createHttpCancelToken,
    this.engineFactory = LlamaEngine.new,
    this.chatIdle = const Duration(minutes: 10),
    List<CatalogModel>? catalog,
  }) {
    for (final model in catalog ?? modelCatalog) {
      final download = _Download(model, root, http, prepare, tokenFactory);
      _downloads[model.role] = download;
      download.state.addListener(_refresh);
    }
    _refresh();
  }

  static const shutdownLimit = Duration(seconds: 5);

  final String root;
  final IHttpClient http;
  final Future<int> Function(String path) prepare;
  final Future<CancelToken> Function() tokenFactory;
  final LlamaEngine Function() engineFactory;
  final Duration chatIdle;
  int? _memory;
  final _installedChats = ValueNotifier<List<String>>(const []);
  ValueListenable<List<String>> get installedChats => _installedChats;
  final _importing = ValueNotifier(false);
  ValueListenable<bool> get importing => _importing;

  final _downloads = <ModelRole, _Download>{};
  final port = ValueNotifier(MlPort.unavailable);
  final _sessions = <(ModelRole, int), LlamaSession>{};
  final _retiring = <Future<void>>{};
  bool _importCancelled = false;
  bool _closed = false;
  Future<void>? _closing;

  Future<void> _admit(ModelRole role, InferenceRequest pending) async {
    Future<T> interruptible<T>(Future<T> work) async {
      final cancelled = Completer<Never>();
      pending.bind(() => cancelled.completeError(InferenceCancelled()));
      try {
        return await Future.any([work, cancelled.future]);
      } finally {
        pending.bind(null);
      }
    }

    while (_retiring.isNotEmpty) {
      await interruptible(Future.wait(_retiring.toList()));
    }
    final bytes = _memory ?? ModelRole.chat9.minimumGB << 30;
    final budget = math.max(bytes * .6, bytes - (10 << 30).toDouble());
    final retrievalGB =
        _sessions.entries
            .where((e) => !e.key.$1.chat && e.value.loaded)
            .length *
        0.7;
    if ((role.peakGBAt(contextTokens(role)) + 1 + retrievalGB) * 1e9 > budget) {
      await interruptible(
        Future.wait([
          for (final e in _sessions.entries)
            if (!e.key.$1.chat) e.value.unloadIfIdle(),
        ]),
      );
    }
  }

  Future<LlamaSession> _chatSession(String id, bool background) async {
    final role = ModelRole.forModel(id);
    if (_closed || role == null || !installedChats.value.contains(id)) {
      throw InferenceCancelled();
    }
    for (final other in ModelRole.chats) {
      if (other == role) continue;
      final otherSession = _sessions[(other, 0)];
      if (otherSession == null) continue;
      if (background && (otherSession.loaded || otherSession.busy)) {
        throw InferenceCancelled();
      }
      _retire(other);
    }
    return _session(role);
  }

  void warmUpChat(String model) {
    final role = ModelRole.forModel(model);
    if (_closed || role == null || !installedChats.value.contains(model)) {
      return;
    }
    final existing = _sessions[(role, 0)];
    if (existing != null && (existing.loaded || existing.busy)) return;
    unawaited(
      _chatSession(model, true)
          .then((s) => s.run((_, _) async {}, background: true))
          .catchError((Object _, StackTrace _) {}),
    );
  }

  int contextTokens(ModelRole role) => role.contextTokens(_memory);
  int contextTokensFor(String model) =>
      ModelRole.forModel(model)?.contextTokens(_memory) ?? localContextTokens;
  int size(ModelRole role) => _downloads[role]!.model.bytes;
  ValueListenable<ModelStatus> status(ModelRole role) =>
      _downloads[role]!.state;

  LlamaSession _session(ModelRole role, [int file = 0]) =>
      _sessions.putIfAbsent((role, file), () {
        final download = _downloads[role]!;
        final draft = download.model.draft;
        return LlamaSession(
          download.path(download.model.files[file]),
          draftPath: draft == null ? null : download.path(draft),
          create: engineFactory,
          chat: role.chat,
          contextLength: () => contextTokens(role),
          template: download.model.template,
          idle: role.chat ? chatIdle : const Duration(minutes: 5),
          admit: role.chat ? (pending) => _admit(role, pending) : null,
          releaseIdle: () =>
              Future.wait([for (final s in _sessions.values) s.unloadIfIdle()]),
        );
      });

  void _retire(ModelRole role) {
    for (final key in _sessions.keys.where((key) => key.$1 == role).toList()) {
      final done = _sessions.remove(key)!.close();
      _retiring.add(done);
      unawaited(
        done.whenComplete(() {
          _retiring.remove(done);
        }),
      );
    }
  }

  void _refresh() {
    bool usable(ModelRole role) =>
        !_closed && _downloads[role]?.state.value.phase == .installed;
    final retrieval = usable(.retrieval);
    if (!retrieval) _retire(.retrieval);
    final available = ModelRole.available(_memory);
    final installed = <String>[];
    for (final role in ModelRole.chats) {
      if (available.contains(role) && usable(role)) {
        installed.add(role.model);
      } else {
        _retire(role);
      }
    }
    if (!listEquals(installed, _installedChats.value)) {
      _installedChats.value = List.unmodifiable(installed);
    }
    final old = port.value;
    final chat = installed.isNotEmpty;
    if (retrieval == (old.embedder != null) && chat == (old.chat != null)) {
      return;
    }
    final files = _downloads[ModelRole.retrieval]!.model.files;
    port.value = MlPort(
      chat: chat ? old.chat ?? QwenChat(_chatSession) : null,
      embedder: retrieval
          ? old.embedder ??
                QwenEmbedder(_session(.retrieval), files.first.sha256)
          : null,
      reranker: retrieval
          ? old.reranker ?? QwenReranker(_session(.retrieval, 1))
          : null,
    );
  }

  Future<void> download(ModelRole role) async {
    if (!_closed) await _downloads[role]!.start();
  }

  Future<void> pause(ModelRole role) => _downloads[role]!.pause();

  Future<void> cancelImports() async {
    _importCancelled = true;
    await Future.wait([
      for (final download in _downloads.values)
        if (download.importing) download.pause(),
    ]);
  }

  Future<ModelImportResult> importFiles(List<String> paths) async {
    if (_closed || _importing.value || paths.isEmpty) {
      return (imported: 0, existing: 0, failed: 0, cancelled: false);
    }
    _importing.value = true;
    _importCancelled = false;
    try {
      final allowedChats = ModelRole.available(_memory).toSet();
      final bySize = <int, List<(_Download, ModelFile)>>{};
      for (final download in _downloads.values) {
        final role = download.model.role;
        if (role.chat && !allowedChats.contains(role)) continue;
        for (final file in download.model.files) {
          (bySize[file.bytes] ??= []).add((download, file));
        }
      }
      var imported = 0, existing = 0, failed = 0;
      var cancelled = false;
      for (final sourcePath in paths) {
        if (_closed || _importCancelled) {
          cancelled = true;
          break;
        }
        FileStat stat;
        try {
          stat = await File(sourcePath).stat();
        } catch (e, s) {
          logger.e('Cannot stat imported model file', error: e, stackTrace: s);
          failed++;
          continue;
        }
        if (stat.type == FileSystemEntityType.notFound) {
          failed++;
          continue;
        }
        if (stat.type != FileSystemEntityType.file) continue;
        final candidates = bySize[stat.size];
        if (candidates == null) continue;
        for (final (download, file) in candidates) {
          if (_closed || _importCancelled) {
            cancelled = true;
            break;
          }
          if (download.locked) continue;
          if (download._complete(file)) {
            existing++;
            break;
          }
          try {
            final outcome = await download.importFile(
              sourcePath,
              file,
              isCancelled: () => _closed || _importCancelled,
            );
            if (outcome == false) continue;
            if (outcome == true) {
              imported++;
            } else {
              cancelled = true;
            }
          } catch (e, s) {
            if (download.state.value.phase != .diskFull) {
              logger.e('Cannot import local model', error: e, stackTrace: s);
            }
            failed++;
          }
          break;
        }
      }
      if (_closed || _importCancelled) cancelled = true;
      return (
        imported: imported,
        existing: existing,
        failed: failed,
        cancelled: cancelled,
      );
    } finally {
      _importing.value = false;
    }
  }

  Future<void> delete(ModelRole role) async {
    final download = _downloads[role]!;
    if (_closed || download.deleting) return;
    download.deleting = true;
    download.update(.deleting);
    try {
      await Future.wait([..._retiring, download.pause()])
          .timeout(shutdownLimit);
      await AppFiles.deleteDir(download.directory);
      download.update(.absent);
    } catch (e, s) {
      logger.e('Cannot remove local model', error: e, stackTrace: s);
      download.update(.fileError);
    } finally {
      download.deleting = false;
    }
  }

  Future<void> close() => _closing ??= _close();
  Future<void> _close() async {
    _closed = true;
    for (final download in _downloads.values) {
      download.state.removeListener(_refresh);
    }
    _refresh();
    await Future.wait([
      ..._retiring,
      for (final download in _downloads.values) download.pause(),
    ]).timeout(shutdownLimit);
  }
}

class _Download {
  _Download(this.model, this.root, this.http, this.prepare, this.tokenFactory) {
    _cleanStale();
    final installed = model.files.every(_complete);
    final received = _received();
    state = ValueNotifier((
      phase: installed
          ? ModelPhase.installed
          : received > 0
          ? ModelPhase.paused
          : ModelPhase.absent,
      received: received,
      speed: 0,
      missing: 0,
    ));
  }

  final CatalogModel model;
  final String root;
  final IHttpClient http;
  final Future<int> Function(String path) prepare;
  final Future<CancelToken> Function() tokenFactory;
  late final ValueNotifier<ModelStatus> state;
  CancelToken? _token;
  Future<void>? _active;
  Future<void>? _importing;
  VoidCallback? _cancelImport;
  bool _paused = false;
  bool deleting = false;
  bool get importing => _importing != null;

  bool get locked => deleting || importing || _active != null;

  String get directory => p.join(root, model.role.name);
  String get _hashDir => model.files.map((f) => f.sha256).join('-');
  // Only the verified downloader publishes a final name in this hash directory.
  String path(ModelFile file) => p.join(directory, _hashDir, file.name);
  bool _complete(ModelFile file) =>
      File(path(file)).statSync().size == file.bytes;
  int _partial(ModelFile file) =>
      File('${path(file)}.part').statSync().size.clamp(0, file.bytes);
  int _received() => model.files.fold(
    0,
    (n, file) => n + (_complete(file) ? file.bytes : _partial(file)),
  );

  void _cleanStale() {
    final dir = Directory(directory);
    if (!dir.existsSync()) return;
    try {
      for (final entry in dir.listSync(followLinks: false)) {
        if (entry is! Directory) continue;
        if (p.basename(entry.path) != _hashDir) {
          entry.deleteSync(recursive: true);
        } else {
          for (final item in entry.listSync(followLinks: false)) {
            if (item is File && item.path.endsWith('.importing')) {
              item.deleteSync();
            }
          }
        }
      }
    } catch (e, s) {
      logger.e('Cannot clean stale model directory', error: e, stackTrace: s);
    }
  }

  void _syncStatus() {
    if (deleting) {
      update(.deleting);
      return;
    }
    final installed = model.files.every(_complete);
    final received = _received();
    update(
      installed
          ? .installed
          : received > 0
          ? .paused
          : .absent,
      received: received,
    );
  }

  /// Returns true if imported, false if mismatched, or null if cancelled.
  Future<bool?> importFile(
    String sourcePath,
    ModelFile file, {
    required bool Function() isCancelled,
  }) async {
    if (locked) return null;
    final done = Completer<void>();
    _importing = done.future;
    _paused = false;
    bool stopped() => deleting || _paused || isCancelled();
    if (!model.files.every(_complete)) update(.verifying);
    String? tmpPath;
    try {
      final dest = path(file);
      await Directory(p.dirname(dest)).create(recursive: true);
      if (stopped()) return null;
      final free = await prepare(root);
      if (stopped()) return null;
      if (file.bytes > free) {
        update(.diskFull, missing: file.bytes - free);
        throw const FileSystemException('Not enough disk space');
      }
      tmpPath = '$dest.${identityHashCode(done)}.importing';
      final staged = await _stageFile(
        sourcePath,
        tmpPath,
        bindCancel: (stop) {
          _cancelImport = stop;
          if (stop != null && stopped()) stop();
        },
      );
      if (staged == null || stopped()) return null;
      if (staged.bytes != file.bytes || staged.sha256 != file.sha256) {
        return false;
      }
      await File(tmpPath).rename(dest);
      tmpPath = null;
      final part = File('$dest.part');
      if (part.existsSync()) part.deleteSync();
      return true;
    } finally {
      _cancelImport = null;
      if (tmpPath != null) {
        final tmp = File(tmpPath);
        if (tmp.existsSync()) tmp.deleteSync();
      }
      _importing = null;
      done.complete();
      if (!deleting && state.value.phase != .diskFull) {
        _syncStatus();
      }
    }
  }

  void update(
    ModelPhase phase, {
    int? received,
    int speed = 0,
    int missing = 0,
  }) {
    state.value = (
      phase: phase,
      received: received ?? _received(),
      speed: speed,
      missing: missing,
    );
  }

  Future<void> start() {
    if (deleting || importing) return Future.value();
    if (_active != null) return _active!;
    if (model.files.every(_complete)) {
      update(.installed);
      return Future.value();
    }
    _paused = false;
    return _active = _run().whenComplete(() {
      _token = null;
      _active = null;
    });
  }

  Future<void> pause() async {
    _paused = true;
    _token?.cancel();
    _cancelImport?.call();
    await Future.wait([?_active, ?_importing]);
  }

  Future<void> _run() async {
    update(.waiting);
    try {
      await Directory(directory).create(recursive: true);
      final free = await prepare(root);
      final missing = model.bytes - _received() - free;
      if (missing > 0) {
        update(.diskFull, missing: missing);
        return;
      }
      final token = _token = await tokenFactory();
      for (final file in model.files) {
        if (_paused) return;
        if (_complete(file)) continue;
        await Directory(p.dirname(path(file))).create(recursive: true);
        await _fetch(file, token);
        if (_paused) return;
      }
      update(.installed);
    } on HttpException catch (e) {
      if (_paused) return;
      switch (e.type) {
        case .diskFull:
          final available = await prepare(root).catchError((_) => 0);
          final missing = model.bytes - _received() - available;
          update(.diskFull, missing: missing.clamp(1, model.bytes));
        case .hashMismatch:
          update(.damaged);
        case .unknown:
          update(.fileError);
        default:
          update(.networkError);
      }
    } catch (e, s) {
      logger.e('Model download failed', error: e, stackTrace: s);
      update(.fileError);
    } finally {
      if (deleting) {
        update(.deleting);
      } else if (_paused) {
        _syncStatus();
      }
    }
  }

  Future<void> _fetch(ModelFile file, CancelToken token) async {
    final dest = path(file);
    final source = ModelSource.of(MoodiaryKVs.modelSource.get());
    var last = _partial(file);
    final offset = _received() - last;
    var speed = 0;
    final clock = Stopwatch()..start();
    update(last == file.bytes ? .verifying : .downloading);
    await http.downloadFile(
      file.sources[source]!,
      dest,
      size: file.bytes,
      sha256: file.sha256,
      silent: true,
      cancel: token,
      onProgress: (received, _) {
        if (_paused) return;
        final elapsed = clock.elapsedMilliseconds;
        if (elapsed < 200 && received != file.bytes) return;
        if (elapsed > 0) {
          speed = ((received - last) * 1000 ~/ elapsed).clamp(0, 1 << 40);
        }
        clock.reset();
        last = received;
        update(
          received == file.bytes ? .verifying : .downloading,
          received: offset + received,
          speed: speed,
        );
      },
    );
  }
}

Future<({int bytes, String sha256})?> _stageFile(
  String sourcePath,
  String destPath, {
  required void Function(VoidCallback?) bindCancel,
}) async {
  final port = ReceivePort();
  final exitPort = ReceivePort();
  final done = Completer<({int bytes, String sha256})?>();
  final isolate = await Isolate.spawn(_stageWorker, (
    port.sendPort,
    sourcePath,
    destPath,
  ), onExit: exitPort.sendPort);
  void stop() {
    isolate.kill(priority: Isolate.immediate);
    port.close();
    if (!done.isCompleted) done.complete(null);
  }

  port.listen((msg) {
    port.close();
    if (done.isCompleted) return;
    if (msg is (int, String)) {
      done.complete((bytes: msg.$1, sha256: msg.$2));
    } else {
      done.completeError(msg!);
    }
  });
  bindCancel(stop);
  try {
    return await done.future;
  } finally {
    bindCancel(null);
    port.close();
    isolate.kill(priority: Isolate.immediate);
    await exitPort.first;
    exitPort.close();
  }
}

void _stageWorker((SendPort, String, String) args) {
  final (reply, sourcePath, destPath) = args;
  RandomAccessFile? input;
  RandomAccessFile? output;
  try {
    input = File(sourcePath).openSync();
    output = File(destPath).openSync(mode: FileMode.writeOnly);
    late Digest value;
    final hasher = sha256.startChunkedConversion(
      ChunkedConversionSink<Digest>.withCallback((chunks) {
        value = chunks.single;
      }),
    );
    final buf = Uint8List(1 << 20);
    var bytes = 0;
    while (true) {
      final n = input.readIntoSync(buf);
      if (n == 0) break;
      bytes += n;
      hasher.addSlice(buf, 0, n, false);
      output.writeFromSync(buf, 0, n);
    }
    hasher.close();
    output.flushSync();
    reply.send((bytes, value.toString()));
  } catch (e) {
    reply.send(e);
  } finally {
    output?.closeSync();
    input?.closeSync();
  }
}
