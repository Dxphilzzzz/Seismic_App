import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seismic_app/features/admin/screens/admin_login_screen.dart';

void main() {
  testWidgets('shows Firebase setup guidance when not configured', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: AdminLoginScreen()));

    expect(
      find.text('Firebase is not configured for this build.'),
      findsOneWidget,
    );
    expect(find.text('Sign in'), findsNothing);
  });
}
