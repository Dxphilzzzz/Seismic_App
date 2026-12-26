import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../../models/wave.dart';
import '../../services/sensor_service.dart';

/// The live waveform for the seismograph. It uses mobile data (about 2.5 MB an
/// hour), so it is only downloaded while the seismograph is on the screen
/// ([show] / [hide]). Coming back continues after the newest record.
class WaveProvider with ChangeNotifier {
  /// Keep listening this long after the chart leaves the screen.
  static const leaveWait = Duration(seconds: 10);
  static const _joinWait = Duration(milliseconds: 100);

  final SensorService _service;
  WaveProvider(this._service);

  final _records = SplayTreeMap<int, Wave>(); // by first sample
  Wave _wave = Wave.join(const []);
  StreamSubscription<Object?>? _subscription;
  Timer? _leaveTimer;
  Timer? _joinTimer;
  int? _loadedFrom;

  Wave get wave => _wave;
  bool get isListening => _subscription != null;

  /// The chart is visible and wants [window] up to the [newest] reading.
  void show(Duration window, DateTime newest) {
    _leaveTimer?.cancel();
    _leaveTimer = null;
    final from = newest.subtract(window).millisecondsSinceEpoch - 2000;
    final wider = _loadedFrom != null && from < _loadedFrom! - 4000;
    if (_subscription != null && !wider) return;
    _subscription?.cancel();
    final have = _records.isEmpty ? 0 : _records.lastKey()!;
    // Continue after what is here, unless the window got wider or it was long ago.
    final resume = have > from && !wider;
    if (!resume) _loadedFrom = from;
    _subscription = _service
        .waveStream(resume ? have + 1 : from)
        .listen(_add, onError: _failed);
  }

  /// The chart left the screen.
  void hide() {
    if (_subscription == null) return;
    _leaveTimer ??= Timer(leaveWait, _stop);
  }

  void _stop() {
    _leaveTimer = null;
    _subscription?.cancel();
    _subscription = null;
  }

  void _add(Object? value) {
    final record = Wave.tryParse(value);
    if (record == null) return;
    _records[record.t.first.round()] = record;
    // The first load is up to 300 records: join them once.
    _joinTimer ??= Timer(_joinWait, () {
      _joinTimer = null;
      final oldest = _records.lastKey()! - Wave.keep.inMilliseconds;
      _records.removeWhere((t, _) => t < oldest);
      _wave = Wave.join(_records.values.toList());
      notifyListeners();
    });
  }

  /// E.g. refused by the rules: the chart says there is no waveform. The rest
  /// of the app (readings, alarm) does not depend on it.
  void _failed(Object error) {
    debugPrint('Waveform: $error');
    _stop();
  }

  @override
  void dispose() {
    _leaveTimer?.cancel();
    _joinTimer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }
}
