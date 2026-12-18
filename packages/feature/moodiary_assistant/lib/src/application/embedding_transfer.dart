import 'package:moodiary_http/moodiary_http.dart';
import 'package:moodiary_ml/moodiary_ml.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'embedding_transfer.g.dart';

typedef DownloadProgress = ({
  EmbeddingModelSpec spec,
  CancelToken? cancel,
  int received,
  int total,
});

/// Progress and cancellation remain available after the picker is dismissed.
@Riverpod(keepAlive: true)
class EmbeddingTransfer extends _$EmbeddingTransfer {
  @override
  DownloadProgress? build() => null;

  void update(DownloadProgress? progress) {
    if (ref.mounted) state = progress;
  }
}
