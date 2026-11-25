import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

class FirebaseConfiguration {
  static const useFirebaseEmulators = bool.fromEnvironment(
    'USE_FIREBASE_EMULATORS',
    defaultValue: false,
  );
  static const firebaseEmulatorHost = String.fromEnvironment(
    'FIREBASE_EMULATOR_HOST',
    defaultValue: '127.0.0.1',
  );
  static const defaultAdminEmail = String.fromEnvironment(
    'DEFAULT_ADMIN_EMAIL',
    defaultValue: useFirebaseEmulators
        ? 'test-admin@seismic.local'
        : 'admin@seismic.app',
  );
  static const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const messagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const databaseUrl = String.fromEnvironment('FIREBASE_DATABASE_URL');
  static const readingsPath = String.fromEnvironment(
    'FIREBASE_READINGS_PATH',
    defaultValue: 'readings',
  );

  static bool get isConfigured =>
      apiKey.isNotEmpty &&
      appId.isNotEmpty &&
      messagingSenderId.isNotEmpty &&
      projectId.isNotEmpty &&
      databaseUrl.isNotEmpty;

  static Future<void> configureEmulators() async {
    if (!useFirebaseEmulators) return;
    if (!projectId.startsWith('demo-')) {
      throw StateError(
        'Firebase emulators require a project ID starting with "demo-".',
      );
    }
    if (!const {'localhost', '127.0.0.1', '10.0.2.2'}
        .contains(firebaseEmulatorHost)) {
      throw StateError('The Firebase emulator host must be a local address.');
    }

    await FirebaseAuth.instance.useAuthEmulator(firebaseEmulatorHost, 9099);
    FirebaseDatabase.instance.useDatabaseEmulator(firebaseEmulatorHost, 9000);
  }

  static FirebaseOptions get options => FirebaseOptions(
    apiKey: apiKey,
    appId: appId,
    messagingSenderId: messagingSenderId,
    projectId: projectId,
    databaseURL: databaseUrl,
  );
}
