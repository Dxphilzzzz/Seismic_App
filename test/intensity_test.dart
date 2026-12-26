import 'package:flutter_test/flutter_test.dart';
import 'package:seismic_app/core/utils/analytics.dart';
import 'package:seismic_app/core/utils/intensity.dart';
import 'package:seismic_app/models/seismic_data.dart';

import 'fake_sensor.dart';

void main() {
  test('PEIS levels start at the thresholds of FIREBASE_CONTRACT.md', () {
    const from = {
      2: 0.8,
      3: 2.9,
      4: 12.9,
      5: 44.5,
      6: 83.0,
      7: 155.0,
      8: 288.0,
      9: 1000.0, //
    };
    from.forEach((level, gal) {
      expect(peis(gal * 1.03)!.level, level, reason: '$gal gal');
      expect(peis(gal * 0.95)!.level, level - 1, reason: 'below $gal gal');
    });
    expect(peis(0.3)!.level, 1);
    expect(peis(null), isNull);
  });

  test('reads the optional pga of a reading', () {
    final record = <String, Object?>{
      'magnitude': 9.79, 'status': 'WEAK', 'x': 0, 'y': 0, 'z': 9.7, //
      'timestamp': 1797572286000,
    };
    expect(SeismicData.fromRealtimeDatabase('a', record).pga, isNull);
    final r = SeismicData.fromRealtimeDatabase('a', {...record, 'pga': 15});
    expect(r.pga, 15.0);
    expect(r.peisInfo!.label, 'PEIS IV');
  });

  test('reads an event and rejects an incomplete one', () {
    final record = <String, Object?>{
      'start': 1797572153195, 'end': 1797572156000, //
      'timestamp': 1797572156000, 'pga': 28.686, 'magnitude': 10.15563,
      'status': 'WEAK', 'x': -0.04589, 'y': 0.8445, 'z': 10.12035,
    };
    final e = SeismicEvent.fromRealtimeDatabase('1797572153195', record);
    expect(e.peisInfo.level, 4);
    expect(e.duration.inMilliseconds, 2805);
    expect(
      () => SeismicEvent.fromRealtimeDatabase('b', {...record}..remove('pga')),
      throwsFormatException,
    );
  });

  test('analytics count detected events, not readings', () {
    final now = DateTime(2026, 12, 24, 12);
    final a = Analytics(const [], [
      testEvent(now.subtract(const Duration(days: 2)), 5),
      testEvent(now.subtract(const Duration(hours: 3)), 5),
      testEvent(now.subtract(const Duration(minutes: 5)), 20),
      testEvent(now.subtract(const Duration(minutes: 2)), 20),
    ], now);
    expect((a.lastDay, a.lastHour), (3, 2));
    expect(a.mostFrequent!.level, 4); // tie: the higher level
    expect(a.averagePga, isNull);
  });
}
