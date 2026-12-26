import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/providers/seismic_provider.dart';
import '../../core/utils/intensity.dart';
import '../../models/seismic_data.dart';

class AlarmInfo {
  final PeisInfo peis;
  final double pga;
  final DateTime timestamp;
  const AlarmInfo(this.peis, this.pga, this.timestamp);
}

/// Decides when the earthquake alarm opens and closes: the same rules as the
/// web app (Seismic-web/src/components/dashboard/QuakeAlert.tsx).
///
/// - The 2 newest readings, from consecutive 2-s windows, both PEIS IV+ → the
///   full-screen alarm. Both PEIS III → a silent "Shaking felt" notice.
/// - Only NEW readings ≤ 30 s old count: never the history that Firebase sends
///   at start-up, and never the node's backlog after an internet outage.
/// - It closes 60 s after the last qualifying reading. "I'm safe" closes it
///   until a higher level comes or 2 minutes pass.
class AlarmController extends ChangeNotifier {
  static const quietClose = Duration(seconds: 60);
  static const reopenAfter = Duration(minutes: 2);
  static const noticeClose = Duration(seconds: 20);
  static const maxAge = Duration(seconds: 30);

  final SeismicProvider _provider;

  /// Start sound, vibration and notification. [rising]: already open, and the
  /// level went up.
  final void Function(AlarmInfo info, {required bool rising}) onAlarm;
  final VoidCallback onClose;

  DateTime? _newest;
  AlarmInfo? _alarm;
  AlarmInfo? _notice;
  int _dismissedLevel = 0;
  DateTime? _dismissedAt;
  Timer? _closeTimer;
  Timer? _noticeTimer;

  AlarmController(
    this._provider, {
    required this.onAlarm,
    required this.onClose,
  }) {
    _provider.addListener(_check);
  }

  AlarmInfo? get alarm => _alarm;
  AlarmInfo? get notice => _notice;

  void _check() {
    final reading = _provider.currentData;
    if (reading == null) return;
    final time = reading.timestamp;
    if (_newest != null && !time.isAfter(_newest!)) return;
    _newest = time;
    final now = _provider.now;
    if (time.isBefore(_provider.startedAt) || now.difference(time) > maxAge) {
      return;
    }

    final Sustained<SeismicData>(:level, :peak) = _provider.sustainedLevel;
    if (peak == null) return;
    AlarmInfo info(int l) =>
        AlarmInfo(PeisInfo(l), peak.pga ?? 0, peak.timestamp);

    if (level >= alertLevel) {
      final open = _alarm;
      if (open == null &&
          level <= _dismissedLevel &&
          _dismissedAt != null &&
          now.difference(_dismissedAt!) < reopenAfter) {
        return;
      }
      _closeTimer?.cancel();
      _closeTimer = Timer(quietClose, _close);
      if (open == null || level >= open.peis.level) {
        final rising = open != null && level > open.peis.level;
        _alarm = info(level);
        _clearNotice();
        if (open == null || rising) onAlarm(_alarm!, rising: rising);
        notifyListeners();
      }
    } else if (level >= noticeLevel && _alarm == null) {
      _notice = info(level);
      _noticeTimer?.cancel();
      _noticeTimer = Timer(noticeClose, dismissNotice);
      notifyListeners();
    }
  }

  /// "I'm safe".
  void dismiss() {
    if (_alarm == null) return;
    _dismissedLevel = _alarm!.peis.level;
    _dismissedAt = _provider.now;
    _close();
  }

  void dismissNotice() {
    _clearNotice();
    notifyListeners();
  }

  void _clearNotice() {
    _noticeTimer?.cancel();
    _notice = null;
  }

  void _close() {
    _closeTimer?.cancel();
    _alarm = null;
    onClose();
    notifyListeners();
  }

  @override
  void dispose() {
    _provider.removeListener(_check);
    _closeTimer?.cancel();
    _noticeTimer?.cancel();
    super.dispose();
  }
}
