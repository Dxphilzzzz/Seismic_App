import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seismic_app/core/providers/wave_provider.dart';
import 'package:seismic_app/models/wave.dart';

import 'fake_sensor.dart';

/// A /wave record as SIM/uplink/wave.py writes it.
Map<String, Object> waveRecord(int t, {double amp = 0.01, int k = 1}) {
  const n = 100;
  final data = ByteData(n * 6);
  for (var axis = 0; axis < 3; axis++) {
    for (var i = 0; i < n; i++) {
      final v = amp * (axis + 1) * math.sin(i / 5);
      data.setInt16(2 * (axis * n + i), (v / 1e-5 / k).round(), Endian.little);
    }
  }
  return {
    't': t,
    'd': 1980,
    'k': k,
    'v': base64Encode(Uint8List.sublistView(data)),
  };
}

void main() {
  const t0 = 1797000000000;

  test('decodes a record: times, axes, sign, multiplier', () {
    for (final (amp, k) in [(0.01, 1), (3.0, 40)]) {
      final w = Wave.tryParse(waveRecord(t0, amp: amp, k: k))!;
      expect(w.length, 100);
      expect(w.t.first, t0);
      expect(w.t.last, t0 + 1980);
      for (final i in [0, 7, 23, 99]) {
        final v = amp * math.sin(i / 5);
        expect(w.x[i], closeTo(v, k * 1e-5));
        expect(w.z[i], closeTo(3 * v, k * 1e-5));
        expect(w.m[i], closeTo(v.abs() * math.sqrt(14), 3 * k * 1e-5));
      }
    }
  });

  test('the same record as the web decoder and the node (fixed bytes)', () {
    // x = 1, -1; y = 256, 0; z = -32768, 32767 (int16 little-endian)
    final v = base64Encode([1, 0, 255, 255, 0, 1, 0, 0, 0, 128, 255, 127]);
    final w = Wave.tryParse({'t': t0, 'd': 20, 'k': 2, 'v': v})!;
    expect(w.x, [closeTo(2e-5, 1e-12), closeTo(-2e-5, 1e-12)]);
    expect(w.y, [closeTo(512e-5, 1e-12), 0]);
    expect(w.z, [closeTo(-0.65536, 1e-9), closeTo(0.65534, 1e-9)]);
  });

  test('unreadable records are skipped', () {
    final good = waveRecord(t0);
    for (final bad in [
      null,
      5,
      {...good, 'v': '***'},
      {...good, 'v': 'AAAA'},
      {...good, 't': 'x'},
      {...good, 'k': 0},
      {...good}..remove('d'),
    ]) {
      expect(Wave.tryParse(bad), isNull);
    }
  });

  test('downloads only while shown, and continues after the newest', () {
    fakeAsync((async) {
      final sensor = FakeSensor();
      final p = WaveProvider(sensor);
      final newest = DateTime.fromMillisecondsSinceEpoch(t0);
      const window = Duration(minutes: 1);
      p.show(window, newest);
      expect(sensor.waveStarts, [t0 - 62000]);
      p.show(window, newest.add(const Duration(seconds: 2)));
      expect(sensor.waveStarts.length, 1);
      for (final t in [t0, t0 - 2000, t0]) {
        sensor.wave.add(waveRecord(t)); // out of order + repeated
      }
      async.elapse(const Duration(seconds: 1));
      expect(p.wave.length, 200);
      expect(p.wave.t.first, t0 - 2000);

      p.hide();
      async.elapse(const Duration(seconds: 9));
      expect(p.isListening, isTrue);
      async.elapse(const Duration(seconds: 2));
      expect(p.isListening, isFalse);
      p.show(window, newest.add(const Duration(seconds: 20)));
      expect(sensor.waveStarts.last, t0 + 1);
      p.show(const Duration(minutes: 5), newest);
      expect(sensor.waveStarts.last, t0 - 302000);

      sensor.wave.add(waveRecord(t0 + 700000));
      async.elapse(const Duration(seconds: 1));
      expect(p.wave.length, 100); // older than 10 minutes: dropped
      sensor.wave.addError(StateError('permission-denied'));
      expect(p.isListening, isFalse);
      p.dispose();
    });
  });
}
