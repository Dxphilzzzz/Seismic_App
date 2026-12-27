import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:seismic_app/core/theme/app_theme.dart';
import 'package:seismic_app/core/utils/shaking.dart';
import 'package:seismic_app/features/admin/screens/admin_estimator_screen.dart';
import 'package:seismic_app/features/analytics/widgets/outlook_card.dart';
import 'package:seismic_app/i18n/app_texts.dart';

void main() {
  final text = File(ShakingModel.asset).readAsStringSync();
  final model = ShakingModel.parse(text);
  final town = model.towns.firstWhere((t) => t.name == 'Banaybanay');

  test('the same answers as the training notebook', () {
    final examples = (jsonDecode(text) as Map)['shaking']['examples'] as List;
    expect(examples, hasLength(6));
    for (final e in examples.cast<List<dynamic>>()) {
      final v = [for (final n in e) (n as num).toDouble()];
      final raw = model.raw(v[0], v[1], v[2]);
      expect(raw, closeTo(v[3], 1e-9));
      expect(ShakingModel.level(raw), v[4].toInt());
    }
  });

  test('a range of one level below and above', () {
    final a =
        model.estimate(
              magnitude: 6.5,
              depth: 30,
              lat: 7.2,
              lon: 126.9,
              town: town,
            )
            as ShakingRange;
    expect((a.low, a.middle, a.high), (3, 4, 5));
    expect(a.surfaceKm.round(), 101); // as on the node's admin page
    expect(const ShakingRange(1, 0).low, 1);
    expect(const ShakingRange(10, 0).high, 10);
  });

  test('refuses what the model has no records for', () {
    String error(double? m, double? d, double? lat, double? lon, Town? t) =>
        (model.estimate(magnitude: m, depth: d, lat: lat, lon: lon, town: t)
                as ShakingError)
            .message;
    expect(error(8, 30, 7, 126, town), contains('5.0 to 7.4'));
    expect(error(null, 30, 7, 126, town), contains('Magnitude'));
    expect(error(double.nan, 30, 7, 126, town), contains('Magnitude'));
    expect(error(6, 300, 7, 126, town), contains('1 to 169 km'));
    expect(error(6, 30, 126, 7, town), contains('latitude'));
    expect(error(6, 30, 14, 121, town), contains('too far'));
    expect(error(6, 30, 7, 126, null), 'Select a town.');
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

    for (final l in Lang.values) {
      testWidgets('outlook (${l.name})', (tester) async {
        await show(
          tester,
          Scaffold(body: ListView(children: [OutlookCard(model.outlook)])),
          l,
        );
        expect(find.textContaining('2015'), findsOneWidget);
        expect(find.textContaining('{'), findsNothing);
        expect(find.textContaining('outlook.'), findsNothing);
        await tester.tap(find.byTooltip('Seismic activity outlook'));
        await tester.pumpAndSettle();
        expect(find.text('Seismic activity outlook'), findsOneWidget);
      });
    }

    testWidgets('estimator: fill in, estimate, change', (tester) async {
      await show(tester, AdminEstimatorScreen(model: model));
      final list = find.byType(Scrollable).first;
      Future<void> tap(Finder f) async {
        await tester.scrollUntilVisible(f, 120, scrollable: list);
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      final fields = find.byType(TextField);
      for (final (i, v) in ['6,5', '30', '7.2', '126.9'].indexed) {
        await tester.enterText(fields.at(i), v);
      }
      await tap(find.text('Estimate shaking'));
      expect(find.text('Select a town.'), findsOneWidget);

      await tap(find.text('Province'));
      await tester.scrollUntilVisible(
        find.text('Davao Oriental').last,
        120,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Davao Oriental').last);
      await tester.pumpAndSettle();
      expect(find.text('Select a town.'), findsNothing);
      await tap(find.text('Town'));
      await tester.tap(find.text('Banaybanay').last);
      await tester.pumpAndSettle();
      await tap(find.text('Estimate shaking'));
      await tester.scrollUntilVisible(
        find.text('PEIS III to V'),
        120,
        scrollable: list,
      );
      expect(
        find.text('Banaybanay, Davao Oriental · 101 km from the epicenter'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.textContaining('Do not use this to tell people'),
        120,
        scrollable: list,
      );

      // New numbers clear the old answer.
      await tester.drag(find.byType(ListView), const Offset(0, 2000));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), '7');
      await tester.pumpAndSettle();
      expect(find.text('PEIS III to V', skipOffstage: false), findsNothing);
    });

    testWidgets('no model file: says so', (tester) async {
      await show(tester, const AdminEstimatorScreen(model: null));
      expect(find.textContaining('not available'), findsOneWidget);
    });
  });
}
