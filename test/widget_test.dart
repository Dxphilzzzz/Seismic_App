import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:seismic_app/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:hive/hive.dart';
import 'package:seismic_app/core/providers/seismic_provider.dart';
import 'package:seismic_app/models/seismic_data.dart';
import 'package:seismic_app/services/mock_sensor_service.dart';

void main() {
  Directory? testDirectory;

  setUpAll(() async {
    testDirectory = await Directory.systemTemp.createTemp('seismic-test-');
    Hive.init(testDirectory!.path);
    Hive.registerAdapter(SeismicDataAdapter());
    await Hive.openBox<SeismicData>('seismic_data_box');
  });

  tearDownAll(() async {
    await Hive.close();
    await testDirectory?.delete(recursive: true);
  });

  testWidgets('Dashboard renders live monitoring overview', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => SeismicProvider(MockSensorService()),
        child: const SeismicMonitoringApp(),
      ),
    );

    expect(find.byType(BottomNavigationBar), findsOneWidget);
    expect(find.text('Reports'), findsOneWidget);
    expect(find.text('Real-time seismic activity'), findsOneWidget);
    expect(find.text('SYSTEM NORMAL'), findsOneWidget);
  });
}
