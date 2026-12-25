import 'dart:typed_data';

import 'chat.dart';
import 'inference_request.dart';

class InferenceCancelled implements Exception {}

class InferenceOutOfMemory implements Exception {}

/// One model per instance. Change the id when weights or preprocessing change.
abstract interface class SemanticEmbedder {
  String get modelId;
  int get dim;

  Future<Float32List> embedQuery(String text, {InferenceRequest? request});

  /// One vector per document, in input order.
  Future<List<Float32List>> embedPassages(List<String> texts);

  /// Interrupt pending work and wait for it to stop.
  Future<void> cancel();
}

abstract interface class Reranker {
  /// One score per candidate, in input order. Higher scores are more relevant.
  Future<List<double>> rerank(
    String query,
    List<String> candidates, {
    InferenceRequest? request,
  });
}

final class MlPort {
  const MlPort({this.embedder, this.reranker, this.chat});

  static const unavailable = MlPort();

  final SemanticEmbedder? embedder;
  final Reranker? reranker;
  final ChatGeneration? chat;
}
