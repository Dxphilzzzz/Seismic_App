import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seismic_app/core/providers/seismic_provider.dart';
import 'package:seismic_app/features/dashboard/widgets/seismograph_panel.dart';
import 'package:seismic_app/features/dashboard/widgets/trace_chart.dart';
import 'package:seismic_app/features/help/help_sheet.dart';
import 'package:seismic_app/core/utils/shaking.dart';
import 'package:seismic_app/i18n/app_texts.dart';
import 'package:seismic_app/main.dart';

import 'fake_sensor.dart';
import 'wave_test.dart' show waveRecord;

void main() {
  late FakeSensor sensor;
  late LangController lang;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // The sound and notification plugins do not exist in tests.
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in [
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers.global',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(name),
        (_) async => null,
      );
    }
    await AppTexts.load();
    await ShakingModel.load();
    sensor = FakeSensor();
    lang = LangController();
  });

  Future<void> start(WidgetTester tester, {bool configured = true}) async {
    tester.view.physicalSize = const Size(320, 568); // a small phone
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      SeismicMonitoringApp(sensor: configured ? sensor : null, lang: lang),
    );
    await tester.pump();
  }

  Future<void> stop(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 3));
  }

  Future<void> goLive(WidgetTester tester, [double? pga = 0.3]) async {
    sensor.connection.add(true);
    final now = DateTime.now();
    sensor.reading(now.add(const Duration(seconds: 1)), pga);
    sensor.reading(now.add(const Duration(seconds: 3)), pga);
    sensor.events.add([testEvent(now, 28.7)]);
    await tester.pump();
    await tester.pump();
  }

  testWidgets('no Firebase settings: says so, no made-up data', (tester) async {
    await start(tester, configured: false);
    expect(find.text('The app is not set up'), findsOneWidget);
    await stop(tester);
  });

  testWidgets('old data only: "The sensor is offline"', (tester) async {
    await start(tester);
    expect(find.text('Connecting to the sensor…'), findsOneWidget);
    sensor.connection.add(true);
    sensor.reading(DateTime.now().subtract(const Duration(days: 6)), 0.3);
    await tester.pump();
    expect(find.text('OFFLINE'), findsNothing); // readings may still arrive
    await tester.pump(SeismicProvider.connectedWait);
    await tester.pump();
    expect(find.text('The sensor is offline'), findsOneWidget);
    expect(find.text('Working'), findsNWidgets(2));
    expect(find.text('Problem'), findsOneWidget);
    expect(find.text('OFFLINE'), findsOneWidget);
    expect(find.textContaining('Last reading:'), findsOneWidget);
    await stop(tester);
  });

  testWidgets('never connected: names the internet or the server', (
    tester,
  ) async {
    sensor.internet = false;
    await start(tester);
    await tester.pump(const Duration(seconds: 14));
    expect(find.text('Connecting to the sensor…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('No internet connection'), findsOneWidget);
    expect(find.text('http://10.0.0.1'), findsOneWidget);
    expect(find.text('See past records'), findsNothing);
    sensor.internet = true; // the next check finds the internet, not Firebase
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text('The server does not answer'), findsOneWidget);
    await stop(tester);
  });

  testWidgets('Firebase refuses the readings: a server problem', (
    tester,
  ) async {
    await start(tester);
    sensor.connection.add(true);
    sensor.errors.add(StateError('permission-denied'));
    await tester.pump(SeismicProvider.connectedWait);
    await tester.pump();
    expect(find.text('The server does not answer'), findsOneWidget);
    await stop(tester);
  });

  testWidgets('an open alarm survives a lost connection', (tester) async {
    await start(tester);
    await goLive(tester, 120);
    expect(find.text('DROP, COVER and HOLD ON'), findsOne);
    sensor.internet = false;
    sensor.connection.add(false);
    await tester.pump(SeismicProvider.lostWait);
    await tester.pump();
    expect(find.text('No internet connection'), findsOne);
    expect(find.text('DROP, COVER and HOLD ON'), findsOne);
    await stop(tester);
  });

  testWidgets('seismograph: wave, show, pinch, drag, live', (tester) async {
    await start(tester);
    await goLive(tester);
    final list = find.byType(ListView).first;
    await tester.dragUntilVisible(
      find.byType(SeismographPanel),
      list,
      const Offset(0, -150),
    );
    await tester.pump();
    expect(find.text('Waiting for the waveform…'), findsOne);
    expect(sensor.waveStarts.length, 1);
    final now = DateTime.now().millisecondsSinceEpoch;
    for (var i = 60; i > 0; i--) {
      sensor.wave.add(waveRecord(now - i * 2000));
    }
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump();
    final chart = find.byType(TraceChart);
    expect(chart, findsOne);
    TraceView view() => tester.widget<TraceChart>(chart).view.value!;
    expect(view().span, 300000);
    expect(view().channels.map((c) => c.label), ['HNZ', 'HNN', 'HNE']);

    await tester.scrollUntilVisible(
      find.text('Pause'),
      -80,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('All 3').first);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Combined').last);
    await tester.pump(const Duration(seconds: 1));
    expect(view().channels.length, 1);

    // Pinch open, mostly up and down: the page must not take it as a scroll.
    await tester.ensureVisible(chart);
    await tester.pump();
    final top = tester.getTopLeft(chart);
    final at = tester.getCenter(chart);
    final a = await tester.startGesture(at - const Offset(5, 20));
    final b = await tester.startGesture(at + const Offset(5, 20));
    for (var i = 0; i < 6; i++) {
      await a.moveBy(const Offset(-3, -10));
      await b.moveBy(const Offset(3, 10));
    }
    await a.up();
    await b.up();
    await tester.pump();
    expect(view().span, inInclusiveRange(60000, 120000));
    expect(tester.getTopLeft(chart), top);
    expect(find.text('Back to live'), findsOne);

    final end = view().end;
    // Look back, a little at a time like a finger.
    await tester.timedDrag(
      chart,
      const Offset(80, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pump();
    expect(view().end, lessThan(end));
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 400));
    expect(view().cursor, isNotNull);

    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 400));
    expect(view().span, 300000);
    expect(view().cursor, isNull);
    expect(find.text('Pause'), findsOne);

    await tester.drag(chart, const Offset(0, -120)); // one finger up: scrolls
    await tester.pump();
    expect(tester.getTopLeft(chart).dy, lessThan(top.dy));

    await tester.tap(find.text('System')); // another tab: stop downloading
    await tester.pump();
    await tester.pump(const Duration(seconds: 11));
    expect(sensor.wave.hasListener, isFalse);
    await tester.tap(find.text('Dashboard'));
    await tester.pump();
    expect(sensor.waveStarts.last, now - 2000 + 1);
    await stop(tester);
  });

  for (final l in Lang.values) {
    testWidgets('offline page, past records, back to LIVE (${l.name})', (
      tester,
    ) async {
      String t(String key) => AppTexts.instance.t(l, key);
      Future<void> tap(String key) async {
        await tester.ensureVisible(find.text(t(key)));
        await tester.pump();
        await tester.tap(find.text(t(key)));
        await tester.pump();
      }

      lang.set(l);
      await start(tester);
      await goLive(tester);
      sensor.internet = false;
      sensor.connection.add(false);
      await tester.pump(const Duration(seconds: 9));
      expect(find.text('LIVE'), findsOne); // a short drop is not "offline"
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.text(t('offline.internet.title')), findsOne);
      expect(find.text(t('offline.safety')), findsOne);

      await tap('offline.again');
      expect(sensor.reconnects, 1);
      expect(find.text(t('offline.checking')), findsOne);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text(t('offline.again')), findsOne);

      await tap('offline.past');
      expect(find.text(t('offline.safety')), findsNothing);
      expect(find.text(t('hero.calm.title')), findsNothing);
      expect(find.text('Current Intensity'), findsOne);
      await tap('offline.back');
      expect(find.text(t('offline.safety')), findsOne);
      await tap('offline.past');

      await goLive(tester);
      expect(find.text(t('hero.calm.title')), findsOne);
      expect(find.text(t('offline.back')), findsNothing);
      await stop(tester);
    });

    testWidgets('live pages fit a small phone (${l.name})', (tester) async {
      lang.set(l);
      await start(tester);
      await goLive(tester);
      expect(find.text(AppTexts.instance.t(l, 'hero.calm.title')), findsOne);
      expect(find.text('LIVE'), findsOne);
      await tester.drag(find.byType(ListView).first, const Offset(0, -900));
      await tester.pump();
      await tester.tap(find.text('Analytics'));
      await tester.pump();
      expect(find.text('Average PGA'), findsOne);
      await tester.scrollUntilVisible(
        find.text('Expected Shaking: Next 7 Days'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Events'));
      await tester.pump();
      expect(find.text('PEIS IV · Moderately Strong'), findsOne);
      await tester.tap(find.text('System'));
      await tester.pump();
      expect(find.text('ADXL355 accelerometer'), findsOne);
      await stop(tester);
    });

    testWidgets('every Help term opens (${l.name})', (tester) async {
      lang.set(l);
      await start(tester);
      await goLive(tester);
      for (final key in AppTexts.instance.order) {
        showHelp(tester.element(find.byType(ListView).first), key);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.text(AppTexts.instance.term(key, l).title), findsWidgets);
        Navigator.of(tester.element(find.byType(HelpSheet))).pop();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }
      await stop(tester);
    });

    testWidgets('alarm covers the app and "I\'m safe" closes it (${l.name})', (
      tester,
    ) async {
      lang.set(l);
      await start(tester);
      await goLive(tester, 120);
      expect(find.text('PEIS VI'), findsWidgets);
      expect(find.text('DROP, COVER and HOLD ON'), findsOne);
      expect(find.text(AppTexts.instance.t(l, 'alert.kicker')), findsOne);
      await tester.tap(find.text(AppTexts.instance.t(l, 'alert.dismiss')));
      await tester.pump();
      expect(find.text('DROP, COVER and HOLD ON'), findsNothing);
      await stop(tester);
    });
  }
}
