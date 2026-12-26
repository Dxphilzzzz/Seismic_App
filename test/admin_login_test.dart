import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seismic_app/features/admin/screens/admin_login_screen.dart';
import 'package:seismic_app/services/admin_auth_service.dart';

void main() {
  test('SIM or an email signs in; other usernames do not', () {
    for (final login in ['SIM', 'sim', ' Sim ']) {
      expect(AdminAuthService.emailFor(login), 'admin@seismic.app');
    }
    expect(AdminAuthService.emailFor(' a@b.c '), 'a@b.c');
    expect(AdminAuthService.emailFor('bob'), isNull);
  });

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
