import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:seismic_app/core/providers/seismic_provider.dart';
import 'package:seismic_app/core/theme/app_theme.dart';
import 'package:seismic_app/features/admin/screens/admin_activities_screen.dart';
import 'package:seismic_app/features/admin/screens/admin_home_screen.dart';
import 'package:seismic_app/features/admin/screens/admin_location_screen.dart';
import 'package:seismic_app/features/admin/screens/admin_periods_screen.dart';
import 'package:seismic_app/features/admin/screens/admin_specs_screen.dart';
import 'package:seismic_app/features/admin/widgets/node_status_panel.dart';
import 'package:seismic_app/i18n/app_texts.dart';
import 'package:seismic_app/models/node_place.dart';
import 'package:seismic_app/models/node_report.dart';
import 'package:seismic_app/services/location_changes.dart';
import 'package:seismic_app/services/node_admin_service.dart';

import 'fake_sensor.dart';

/// TEST FIXTURE only: a report of the real node (2026-12-27), other addresses.
Map<String, dynamic> record() =>
    (jsonDecode(File('test/node_report_fixture.json').readAsStringSync())
            as Map<String, dynamic>)['node-1']
        as Map<String, dynamic>;

NodeReport reportAt(
  DateTime time, [
  void Function(Map<String, dynamic> status)? edit,
]) {
  final r = record()..['updated'] = time.millisecondsSinceEpoch;
  if (edit != null) {
    final status = jsonDecode(r['status'] as String) as Map<String, dynamic>;
    edit(status);
    r['status'] = jsonEncode(status);
  }
  return NodeReport.tryParse({'node-1': r})!;
}

const mati = NodePlace(id: 'k1', name: 'Mati Node', place: 'Mati City');

void main() {
  group('report', () {
    final now = DateTime(2026, 12, 27, 20);

    test('the three cards of the node admin page', () {
      final cards = reportAt(now).cards(now);
      expect(cards.map((c) => c.badge), ['CHECK', 'ONLINE', 'PORTAL ON']);
      expect(cards[0].metrics.first.value, '503 Hz');
      final wan = cards[2].metrics.firstWhere(
        (m) => m.label == 'Internet (WAN)',
      );
      expect(wan.value, '192.168.1.50');
    });

    test('an old report means unreachable', () {
      final report = reportAt(now);
      final edge = now.add(NodeReport.timeout);
      expect(report.cards(edge), hasLength(3));
      final late = report.cards(edge.add(const Duration(seconds: 1)));
      expect(late.single.health, Health.unreachable);
    });

    test('problems: sensor stopped, hot, disk low, clock', () {
      final cards = reportAt(now, (s) {
        s['acquisition'] = null;
        s['network'] = null;
        s['gps'] = null;
        s['uplink'] = null;
        (s['system'] as Map)['cpu_temp_c'] = 80;
        (s['time'] as Map)['synced'] = false;
      }).cards(now);
      expect(cards.map((c) => c.badge), ['NO DATA', 'HOT', 'CLOCK']);
      final low = reportAt(
        now,
        (s) => s['storage'] = {'disk_free': 5, 'disk_total': 100},
      ).cards(now);
      expect(low[1].badge, 'DISK LOW');
    });

    test('unreadable data is no report, never an error', () {
      expect(NodeReport.tryParse(null), isNull);
      expect(NodeReport.tryParse('x'), isNull);
      expect(NodeReport.tryParse({'n': 1}), isNull);
      final broken = NodeReport.tryParse({
        'n': {'updated': 1, 'status': '{', 'specs': '[]'},
      })!;
      expect(broken.cards(now), isEmpty);
      expect(broken.requirements, isEmpty);
      expect(broken.periods('day'), isEmpty);
    });

    test('period labels', () {
      expect(NodeReport.periodLabel('2026'), '2026');
      expect(NodeReport.periodLabel('2026-12'), 'Dec 2026');
      expect(NodeReport.periodLabel('2026-12-07'), 'Dec 7, 2026');
    });
  });

  group('locations', () {
    test('the chosen one, else the node label', () {
      var l = const NodeLocations().withNodeLabel({
        'n': {'name': 'Node 1', 'place': 'Banaybanay'},
      });
      expect(l.shown!.label, 'Node 1 · Banaybanay');
      expect(l.available, isFalse);
      l = l.withLocations({
        'current': 'k1',
        'saved': {
          'k1': {'name': 'Mati Node', 'place': 'Mati City'},
          'bad': 3,
        },
      });
      expect(l.shown!.label, 'Mati Node · Mati City');
      expect(l.saved, hasLength(1));
      expect(l.withLocations(null).shown!.name, 'Node 1');
      expect(l.withLocations({'current': 'gone'}).shown!.name, 'Node 1');
    });

    test('changes: the same paths as the web app', () {
      const c = LocationChanges(activityId: 'a', actorEmail: 'e', now: 5);
      expect(c.add(mati, show: true).keys, [
        'locations/saved/k1',
        'locations/current',
        'activityLogs/a',
      ]);
      expect(c.add(mati, show: false), isNot(contains('locations/current')));
      expect(c.select(null)['locations/current'], isNull);
      final removed = c.remove(mati, isCurrent: true);
      expect(removed, containsPair('locations/saved/k1', null));
      expect(removed, containsPair('locations/current', null));
      expect(removed['activityLogs/a'], {
        'type': 'location_changed',
        'message': 'Removed location “Mati Node · Mati City”',
        'timestamp': 5,
        'actor': 'e',
      });
    });
  });

  test('activities, newest first; unreadable ones left out', () {
    final list = NodeAdminService.readActivities({
      'a': {'message': 'old', 'timestamp': 1, 'actor': 'x'},
      'b': {'message': 'new', 'timestamp': 2, 'actor': 'x'},
      'c': 'bad',
    });
    expect(list.map((a) => a.message), ['new', 'old']);
  });

  group('screens on a small phone', () {
    late FakeSensor sensor;
    late ValueNotifier<NodeReportState> report;
    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await AppTexts.load();
      sensor = FakeSensor();
      report = ValueNotifier(NodeReportState(reportAt(DateTime.now())));
    });

    Future<void> show(WidgetTester tester, Widget page) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => LangController()),
            ChangeNotifierProvider(create: (_) => SeismicProvider(sensor)),
          ],
          child: MaterialApp(theme: AppTheme.lightTheme, home: page),
        ),
      );
      sensor.locations.add(
        const NodeLocations(
          nodeLabel: NodePlace(name: 'Node 1', place: 'Banaybanay'),
          saved: [mati],
          available: true,
        ),
      );
      await tester.pump();
    }

    Future<void> stop(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
    }

    Future<void> scrollTo(WidgetTester tester, Finder f) => tester
        .scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);

    testWidgets('admin home', (tester) async {
      await show(
        tester,
        Scaffold(
          body: AdminOverview(
            report: report,
            pages: [
              for (final t in ['Node location', 'Specifications', 'Activities'])
                AdminPage(
                  t,
                  'Name and place shown to the public',
                  Icons.abc,
                  (_) => Text('page $t'),
                ),
            ],
          ),
        ),
      );
      expect(find.text('Node 1 · Banaybanay'), findsOneWidget);
      await scrollTo(tester, find.text('Total Events'));
      await scrollTo(tester, find.text('PORTAL ON'));
      await scrollTo(tester, find.text('Activities'));
      await tester.tap(find.text('Specifications'));
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 4),
      );
      expect(find.text('page Specifications'), findsOneWidget);
      await stop(tester);
    });

    testWidgets('the report gets old while the page is open', (tester) async {
      report.value = NodeReportState(
        reportAt(DateTime.now().subtract(const Duration(minutes: 3))),
      );
      await show(
        tester,
        Scaffold(body: ListView(children: [NodeStatusPanel(report.value)])),
      );
      expect(find.text('UNREACHABLE'), findsOneWidget);
      expect(find.text('Last report: 3m ago'), findsOneWidget);
      await stop(tester);
    });

    testWidgets('no report: says so', (tester) async {
      report.value = const NodeReportState(null);
      await show(tester, AdminSpecsScreen(report: report));
      expect(find.textContaining('does not send'), findsOneWidget);
      await stop(tester);
    });

    testWidgets('specifications: all 11 requirements', (tester) async {
      await show(tester, AdminSpecsScreen(report: report));
      for (final t in ['1. Components', '8. RMS noise', '11. Communication']) {
        await scrollTo(tester, find.text(t));
      }
      await scrollTo(tester, find.text('Node and network'));
      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pump();
      await tester.tap(find.byTooltip('Specifications & requirements'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('PASS: the node meets'), findsOneWidget);
      await stop(tester);
    });

    testWidgets('live requirements: cable out, silent node, back', (
      tester,
    ) async {
      NodeReport at(Duration age, {required bool cable}) {
        final r = record()
          ..['updated'] = DateTime.now().subtract(age).millisecondsSinceEpoch;
        final specs = jsonDecode(r['specs'] as String) as Map<String, dynamic>;
        for (final q in (specs['requirements'] as List).cast<Map>()) {
          q['live'] = const {1, 4, 5, 7, 10, 11}.contains(q['no']);
          if (q['no'] == 11 && !cable) {
            q['status'] = 'gap';
            q['value'] = 'Ethernet (UTP) cable not connected';
          }
        }
        r['specs'] = jsonEncode(specs);
        return NodeReport.tryParse({'node-1': r})!;
      }

      List<String> states(NodeReport r) => [
        for (final q in r.requirements) r.requirementState(q, DateTime.now()),
      ];
      final ok = at(Duration.zero, cable: true);
      final out = at(Duration.zero, cable: false);
      final silent = at(const Duration(minutes: 3), cable: true);
      expect(states(ok)[10], 'pass');
      expect(states(out).where((s) => s == 'unmet'), hasLength(1));
      expect(states(out)[8], 'gap'); // 20-bit: a known limitation, not a fault
      expect(states(silent).where((s) => s == 'unknown'), hasLength(6));

      report.value = NodeReportState(ok);
      await show(tester, AdminSpecsScreen(report: report));
      expect(find.textContaining('NOT MET now'), findsNothing);
      report.value = NodeReportState(out);
      await tester.pump();
      await scrollTo(tester, find.textContaining('1 NOT MET now'));
      await scrollTo(tester, find.textContaining('cable not connected'));
      expect(find.text('NOT MET'), findsOneWidget);
      report.value = NodeReportState(silent);
      await tester.pump();
      expect(find.text('NOT MET'), findsNothing);
      expect(find.text('NO DATA'), findsWidgets);
      report.value = NodeReportState(ok);
      await tester.pump();
      expect(find.text('NO DATA'), findsNothing);
      await stop(tester);
    });

    testWidgets('period comparison: month, day, year', (tester) async {
      await show(tester, AdminPeriodsScreen(report: report));
      expect(find.text('Dec 2026'), findsOneWidget);
      await tester.tap(find.text('Day'));
      await tester.pump();
      expect(find.text('Dec 27, 2026'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await tester.pump();
      await stop(tester);
    });

    testWidgets('location: select, remove, add', (tester) async {
      final calls = <String>[];
      await show(
        tester,
        AdminLocationScreen(
          onSelect: (p) async => calls.add('select ${p?.id}'),
          onAdd: (n, p, {required show}) async => calls.add('add $n|$p|$show'),
          onRemove: (p, {required isCurrent}) async =>
              calls.add('remove ${p.id} $isCurrent'),
        ),
      );
      await tester.tap(find.text('Mati Node'));
      await tester.pump();
      sensor.locations.add(
        const NodeLocations(saved: [mati], currentId: 'k1', available: true),
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Remove'));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
      await tester.pump(const Duration(seconds: 1));
      await scrollTo(tester, find.text('Add location').last);
      await tester.enterText(find.byType(TextFormField).first, ' New   Node ');
      await tester.enterText(find.byType(TextFormField).last, 'Lupon');
      await tester.pump();
      final add = find.widgetWithIcon(
        FilledButton,
        Icons.add_location_alt_outlined,
      );
      await tester.ensureVisible(add);
      await tester.pump();
      await tester.tap(add);
      await tester.pump();
      expect(calls, ['select k1', 'remove k1 true', 'add New Node|Lupon|true']);
      await stop(tester);
    });

    testWidgets('a refused change says so', (tester) async {
      await show(
        tester,
        AdminLocationScreen(
          onSelect: (_) async => throw StateError('refused'),
          onAdd: (_, _, {required show}) async {},
          onRemove: (_, {required isCurrent}) async {},
        ),
      );
      await tester.tap(find.text('Mati Node'));
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('Could not save'), findsOneWidget);
      await stop(tester);
    });

    testWidgets('activities', (tester) async {
      await show(
        tester,
        AdminActivitiesScreen(
          watch: () => Stream.value([
            Activity('Published announcement: Test', 'a@b', DateTime(2026)),
          ]),
        ),
      );
      await tester.pump();
      expect(find.text('Published announcement: Test'), findsOneWidget);
      await stop(tester);
    });
  });
}
