import 'package:flutter_test/flutter_test.dart';
import 'package:seismic_app/features/dashboard/screens/dashboard_screen.dart';
import 'package:seismic_app/features/analytics/screens/analytics_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('debug dashboard small screen', (tester) async {
    FlutterError.onError = (FlutterErrorDetails details) {
      if (details.exceptionAsString().contains('Null check') ||
          details.exceptionAsString().contains('RenderFlex') ||
          details.exceptionAsString().contains('child.hasSize')) {
        print('ERROR DASHBOARD: \${details.exceptionAsString()}');
        print(details.stack);
      }
    };

    // Simulate very small screen
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 3.0; // 266 x 400 logical pixels

    await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
    await tester.pumpAndSettle();
  });

  testWidgets('debug analytics small screen', (tester) async {
    FlutterError.onError = (FlutterErrorDetails details) {
      if (details.exceptionAsString().contains('Null check') ||
          details.exceptionAsString().contains('RenderFlex') ||
          details.exceptionAsString().contains('child.hasSize')) {
        print('ERROR ANALYTICS: \${details.exceptionAsString()}');
        print(details.stack);
      }
    };

    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 3.0;

    await tester.pumpWidget(const MaterialApp(home: AnalyticsScreen()));
    await tester.pumpAndSettle();
  });
}
