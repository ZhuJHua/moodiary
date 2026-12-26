/// Cancellation belongs to one request, never to the shared model load.
final class InferenceRequest {
  InferenceRequest({this.onLoadProgress, this.background = false});
  final bool background;
  final void Function(double)? onLoadProgress;

  bool _cancelled = false;
  void Function()? _stop;
  bool get cancelled => _cancelled;

  void bind(void Function()? stop) {
    _stop = stop;
    if (_cancelled) stop?.call();
  }

  void cancel() {
    _cancelled = true;
    _stop?.call();
    _stop = null;
  }
}
