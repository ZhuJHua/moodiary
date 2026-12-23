import 'dart:async';

import 'package:moodiary_components/moodiary_components.dart';
import 'package:moodiary_logging/moodiary_logging.dart';
import 'package:moodiary_sync/src/data/model/sync_event.dart';

import '../../data/sync_logger.dart';

class SyncLogController extends ChangeNotifier {
  SyncLogController(this.log);
  final SyncLogger log;
  bool _disposed = false;
  List<SyncEvent> events = const [];
  StreamSubscription<SyncEvent>? _sub;
  bool loading = true;
  List<SyncEvent> _pending = [];
  bool problemsOnly = false;
  DateTime selectedDay = .now();

  bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool get viewingToday => sameDay(selectedDay, .now());

  void start() {
    // Subscribe before reading, or events arriving meanwhile are missed.
    _sub = log.events.listen((event) {
      if (_disposed || !viewingToday) return;
      if (loading) {
        _pending.add(event);
      } else {
        events = [...events, event];
        notifyListeners();
      }
    });
    loadDay(.now());
  }

  Future<void> loadDay(DateTime day) async {
    final pending = _pending = [];

    selectedDay = day;
    loading = true;
    events = const [];
    notifyListeners();
    List<SyncEvent> fromFile;
    try {
      fromFile = await log.readDay(day);
    } catch (error, stack) {
      logger.e('读取同步日志失败', error: error, stackTrace: stack);
      fromFile = const [];
    }
    if (_disposed || !identical(pending, _pending)) return;

    events = [...fromFile, ...pending];
    loading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }

  Future<List<DateTime>> days() async {
    final days = await log.availableDays();
    final today = DateTime.now();
    if (!days.any((d) => sameDay(d, today))) days.insert(0, today);
    return days;
  }

  Future<void> clear() async {
    await log.clearAll();
    if (_disposed) return;
    _pending = [];
    events = const [];
    loading = false;
    notifyListeners();
  }

  void toggleFilter() {
    problemsOnly = !problemsOnly;
    notifyListeners();
  }
}
