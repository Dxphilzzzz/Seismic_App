import '../../models/seismic_data.dart';
import 'intensity.dart';

/// The same numbers as the web app's computeAnalytics (src/utils/index.ts):
/// PGA from the loaded readings, counts from the detected events.
class Analytics {
  final double? averagePga;
  final double? peakPga;
  final double? lowestPga;
  final int lastDay;
  final int lastHour;
  final PeisInfo? mostFrequent;

  const Analytics._(
    this.averagePga,
    this.peakPga,
    this.lowestPga,
    this.lastDay,
    this.lastHour,
    this.mostFrequent,
  );

  factory Analytics(
    List<SeismicData> readings,
    List<SeismicEvent> events,
    DateTime now,
  ) {
    final pga = [for (final r in readings) ?r.pga]..sort();
    final counts = <int, int>{};
    for (final e in events) {
      counts.update(e.peisInfo.level, (n) => n + 1, ifAbsent: () => 1);
    }
    // On a tie, the higher level.
    int? top;
    for (final MapEntry(key: level, value: n) in counts.entries) {
      if (top == null ||
          n > counts[top]! ||
          (n == counts[top] && level > top)) {
        top = level;
      }
    }
    int since(Duration d) =>
        events.where((e) => e.start.isAfter(now.subtract(d))).length;
    return Analytics._(
      pga.isEmpty ? null : pga.reduce((a, b) => a + b) / pga.length,
      pga.lastOrNull,
      pga.firstOrNull,
      since(const Duration(hours: 24)),
      since(const Duration(hours: 1)),
      top == null ? null : PeisInfo(top),
    );
  }
}
