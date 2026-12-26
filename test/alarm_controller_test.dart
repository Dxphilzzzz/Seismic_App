import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seismic_app/core/providers/seismic_provider.dart';
import 'package:seismic_app/features/alarm/alarm_controller.dart';

import 'fake_sensor.dart';

void main() {
  final t0 = DateTime(2026, 12, 24, 12);
  late FakeSensor sensor;
  late AlarmController alarm;
  late List<int> started;
  late int closed;

  void run(
    void Function(FakeAsync async, void Function(double pga) tick) body, {
    Duration phoneClockError = Duration.zero,
  }) {
    fakeAsync((async) {
      DateTime trueNow() => t0.add(async.elapsed);
      sensor = FakeSensor();
      final provider = SeismicProvider(
        sensor,
        now: () => trueNow().add(phoneClockError),
      );
      started = [];
      closed = 0;
      alarm = AlarmController(
        provider,
        onAlarm: (info, {required rising}) => started.add(info.peis.level),
        onClose: () => closed++,
      );
      sensor.offset.add(-phoneClockError);
      sensor.connection.add(true);
      body(async, (pga) {
        async.elapse(const Duration(seconds: 2));
        sensor.reading(trueNow(), pga);
      });
      alarm.dispose();
      provider.dispose();
    });
  }

  test('one knock does not start the alarm, two readings in a row do', () {
    run((async, tick) {
      tick(0.3);
      tick(500);
      tick(0.3);
      expect(alarm.alarm, isNull);
      tick(20);
      tick(20);
      expect(alarm.alarm!.peis.level, 4);
      expect(started, [4]);
    });
  });

  test('PEIS III shows only a notice, hidden after 20 s', () {
    run((async, tick) {
      tick(5);
      tick(5);
      expect(alarm.alarm, isNull);
      expect(alarm.notice!.peis.level, 3);
      expect(started, isEmpty);
      async.elapse(const Duration(seconds: 21));
      expect(alarm.notice, isNull);
    });
  });

  test('history from before the start and old backlog never sound', () {
    run((async, tick) {
      sensor.reading(t0.subtract(const Duration(seconds: 4)), 200);
      sensor.reading(t0.subtract(const Duration(seconds: 2)), 200);
      expect(alarm.alarm, isNull);
      async.elapse(const Duration(minutes: 5));
      final old = t0.add(const Duration(minutes: 4));
      sensor.reading(old, 200);
      sensor.reading(old.add(const Duration(seconds: 2)), 200);
      expect(alarm.alarm, isNull);
    });
  });

  test('readings with a gap between them are not "in a row"', () {
    run((async, tick) {
      tick(50);
      async.elapse(const Duration(seconds: 6));
      tick(50);
      expect(alarm.alarm, isNull);
    });
  });

  test('rises to a higher level and closes 60 s after the last one', () {
    run((async, tick) {
      tick(20);
      tick(20);
      tick(100);
      tick(100);
      expect(alarm.alarm!.peis.level, 6);
      expect(started, [4, 6]);
      async.elapse(const Duration(seconds: 59));
      expect(alarm.alarm, isNotNull);
      async.elapse(const Duration(seconds: 2));
      expect(alarm.alarm, isNull);
      expect(closed, 1);
    });
  });

  test('"I\'m safe": quiet for 2 minutes unless the level is higher', () {
    run((async, tick) {
      tick(20);
      tick(20);
      alarm.dismiss();
      tick(20);
      expect(alarm.alarm, isNull);
      tick(100);
      tick(100);
      expect(alarm.alarm!.peis.level, 6);
      alarm.dismiss();
      async.elapse(const Duration(minutes: 2));
      tick(20);
      tick(20);
      expect(alarm.alarm!.peis.level, 4);
    });
  });

  for (final error in const [Duration(minutes: 7), Duration(minutes: -7)]) {
    test('works when the phone clock is wrong by ${error.inMinutes} min', () {
      run((async, tick) {
        tick(20);
        tick(20);
        expect(alarm.alarm, isNotNull);
      }, phoneClockError: error);
    });
  }
}
