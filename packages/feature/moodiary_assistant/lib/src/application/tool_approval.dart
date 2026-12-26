import 'dart:async';

import 'package:moodiary_assistant/src/data/assistant_defs.dart';

class ToolApprovalRequest {
  final String callId;
  final AssistantTool tool;
  final Map<String, dynamic> args;
  final AssistantToolTier tier;

  const ToolApprovalRequest({
    required this.callId,
    required this.tool,
    required this.args,
    required this.tier,
  });
}

// Every pending approval must be settled, including on stop and disposal.
class ToolApprovalGate {
  ToolApprovalGate({this.timeout = const Duration(minutes: 5)});

  final Duration timeout;

  final Map<String, Completer<bool>> _pending = {};

  bool get hasPending => _pending.isNotEmpty;

  Future<bool> request(String callId) {
    final completer = Completer<bool>();
    _pending[callId] = completer;
    final timer = Timer(timeout, () => resolve(callId, false));
    return completer.future.whenComplete(timer.cancel);
  }

  void resolve(String callId, bool approved) {
    final completer = _pending.remove(callId);
    if (completer != null && !completer.isCompleted) {
      completer.complete(approved);
    }
  }

  void declineAll() {
    for (final id in _pending.keys.toList()) {
      resolve(id, false);
    }
  }
}
