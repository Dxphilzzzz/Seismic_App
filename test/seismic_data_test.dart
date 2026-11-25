import 'package:flutter_test/flutter_test.dart';
import 'package:seismic_app/models/seismic_data.dart';

void main() {
  test('classifies readings at the web dashboard thresholds', () {
    expect(classifyIntensity(10.49), AlertLevel.normal);
    expect(classifyIntensity(10.5), AlertLevel.moderate);
    expect(classifyIntensity(11.99), AlertLevel.moderate);
    expect(classifyIntensity(12), AlertLevel.critical);
  });

  test('parses the shared Realtime Database reading schema', () {
    final reading = SeismicData.fromRealtimeDatabase('reading-1', {
      'magnitude': 12.5,
      'status': 'STRONG',
      'x': 1.2,
      'y': -0.5,
      'z': 9.8,
      'timestamp': 1700000000,
    });

    expect(reading.id, 'reading-1');
    expect(reading.intensity, 12.5);
    expect(reading.level, AlertLevel.critical);
    expect(reading.timestamp.millisecondsSinceEpoch, 1700000000000);
    expect(reading.x, 1.2);
    expect(reading.y, -0.5);
    expect(reading.z, 9.8);
  });

  test('rejects invalid Realtime Database readings', () {
    expect(
      () => SeismicData.fromRealtimeDatabase('reading-2', {
        'magnitude': 3,
        'status': 'UNKNOWN',
        'x': 0,
        'y': 0,
        'z': 0,
        'timestamp': 1700000000,
      }),
      throwsFormatException,
    );
  });
}
