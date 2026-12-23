import 'dart:async';

import 'package:moodiary_assistant/src/application/embedding_transfer.dart';
import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_ml/moodiary_ml.dart';
import 'package:moodiary_semantic/moodiary_semantic.dart';

enum ActivationResult { enabled, cancelled, downloadFailed, failed }

class EmbeddingModelActions {
  const EmbeddingModelActions(this.manager, this.index);
  final EmbeddingModelManager manager;
  final EmbedIndexService index;
  Future<int?> rebuild() async {
    try {
      return await index.rebuildAll();
    } catch (e, s) {
      logger.e('semantic rebuild failed', error: e, stackTrace: s);
      return null;
    }
  }

  Future<bool> disable() async {
    try {
      manager.deactivate();
      await index.clearAll();
      return true;
    } catch (e, s) {
      logger.e('disable semantic search failed', error: e, stackTrace: s);
      return false;
    }
  }

  Future<ActivationResult> activate(
    EmbeddingModelSpec spec, {
    required bool downloaded,
    required void Function(DownloadProgress?) publish,
  }) async {
    CancelToken? token;
    try {
      if (!downloaded) {
        token = await manager.createDownloadToken();
      }
      publish((spec: spec, cancel: token, received: 0, total: 0));
      if (token != null) {
        await manager.download(
          spec,
          cancel: token,
          onProgress: (received, total) => publish((
            spec: spec,
            cancel: token,
            received: received,
            total: total,
          )),
        );
        if (token.isCancelled()) return .cancelled;
        publish((
          spec: spec,
          cancel: null,
          received: spec.sizeBytes,
          total: spec.sizeBytes,
        ));
      }
      await manager.activate(spec);
      unawaited(index.drain());

      return .enabled;
    } catch (e, s) {
      if (token?.isCancelled() ?? false) return .cancelled;
      logger.e('activate embedding model failed', error: e, stackTrace: s);
      return e is HttpException ? .downloadFailed : .failed;
    } finally {
      token?.dispose();
      publish(null);
    }
  }
}
