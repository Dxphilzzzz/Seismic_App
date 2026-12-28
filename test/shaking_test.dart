import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:seismic_app/core/theme/app_theme.dart';
import 'package:seismic_app/core/utils/shaking.dart';
import 'package:seismic_app/features/admin/screens/admin_estimator_screen.dart';
import 'package:seismic_app/features/analytics/widgets/next_days_card.dart';
import 'package:seismic_app/i18n/app_texts.dart';

void main() {
  final text = File(ShakingModel.asset).readAsStringSync();
  final model = ShakingModel.parse(text);

  test('the same answers as the training notebook', () {
    final examples = (jsonDecode(text) as Map)['examples'] as List;
    expect(examples, hasLength(6));
    for (final e in examples.cast<List<dynamic>>()) {
      final v = [for (final n in e) (n as num).toDouble()];
      final raw = model.raw(v[0], v[1], v[2]);
      expect(raw, closeTo(v[3], 1e-9));
      expect(ShakingModel.level(raw), v[4].toInt());
    }
  });

  test('the same estimates as on the node', () {
    expect(model.town, 'Banaybanay');
    expect(model.past, hasLength(291));
    expect(model.estimated, hasLength(275)); // the others: outside the limits
    final s = model.strongest;
    expect((s.magnitude, s.surfaceKm.round(), s.report), (7.4, 109, 5));
    expect((s.estimate!.low, s.estimate!.high), (4, 6));
    expect((model.usual.estimate!.low, model.usual.estimate!.high), (1, 3));
  });

  test('a range of one level below and above, from I to X', () {
    expect((const ShakingRange(4.2).low, const ShakingRange(4.2).high), (3, 5));
    expect(const ShakingRange(0).low, 1);
    expect(const ShakingRange(12).high, 10);
  });

  group('on a small phone', () {
    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await AppTexts.load();
    });

    Future<void> show(
      WidgetTester tester,
      Widget page, [
      Lang lang = Lang.en,
    ]) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => LangController()..set(lang),
          child: MaterialApp(theme: AppTheme.lightTheme, home: page),
        ),
      );
    }

    // 17:00 UTC on December 27 is already December 28 in the Philippines.
    var now = DateTime.utc(2026, 12, 27, 17);
    Widget card() => Scaffold(
      body: SingleChildScrollView(child: NextDaysCard(model, now: () => now)),
    );
    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    for (final l in Lang.values) {
      testWidgets('all days and the sources (${l.name})', (tester) async {
        await show(tester, card(), l);
        String t(String key) => AppTexts.instance.t(l, 'next7.$key');
        final range = t(
          'range',
        ).replaceAll('{low}', 'I').replaceAll('{high}', 'III');
        await tap(tester, find.text(t('from')));
        for (var i = 0; i < 7; i++) {
          await tap(tester, find.byKey(ValueKey('day-$i')));
          expect(find.text(range), findsWidgets); // the same on every day
          expect(find.textContaining('{'), findsNothing);
          expect(find.textContaining('next7.'), findsNothing);
        }
        expect(find.textContaining('October 10, 2025'), findsWidgets);
      });
    }

    testWidgets('the past earthquakes of the selected date', (tester) async {
      await show(tester, card());
      expect(find.text('No past earthquake on December 28'), findsOne);
      await tap(tester, find.byKey(const ValueKey('day-1')));
      expect(find.text('Past earthquakes on December 29'), findsOne);
      expect(find.text('December 29, 2018'), findsNWidgets(2));
      expect(find.text('December 29, 2022'), findsOne);
      expect(find.text('11:39 AM'), findsOne); // 03:39 GMT in the list
      expect(find.text('People reported PEIS III'), findsOne);
      // 16:21 GMT on December 29, 2020 is December 30 here.
      await tap(tester, find.byKey(const ValueKey('day-2')));
      expect(find.text('December 30, 2020'), findsOne);
      expect(find.text('12:21 AM'), findsOne);
    });

    testWidgets('a card left open passes midnight', (tester) async {
      await show(tester, card());
      now = now.add(const Duration(days: 1));
      await tester.pump(const Duration(minutes: 1));
      expect(find.text('Past earthquakes on December 29'), findsOne);
    });

    testWidgets('admin page, with and without the model', (tester) async {
      await show(tester, AdminEstimatorScreen(model: model));
      expect(find.text('Expected Shaking: Next 7 Days'), findsOne);
      await show(tester, const AdminEstimatorScreen(model: null));
      expect(find.textContaining('not available'), findsOne);
    });
  });
}
