import 'package:firebase_core/firebase_core.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/firebase/firebase_configuration.dart';
import 'core/providers/seismic_provider.dart';
import 'core/providers/wave_provider.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/shaking.dart';
import 'features/alarm/alarm_overlay.dart';
import 'features/offline/offline_screen.dart';
import 'i18n/app_texts.dart';
import 'services/firebase_sensor_service.dart';
import 'services/notification_service.dart';
import 'services/sensor_service.dart';
import 'shared/widgets/bottom_nav_bar.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppTexts.load();
  await ShakingModel.load();
  await _openStorage();
  final lang = await LangController.open();

  SensorService? sensor;
  if (FirebaseConfiguration.isConfigured) {
    await Firebase.initializeApp(options: FirebaseConfiguration.options);
    await FirebaseConfiguration.configureEmulators();
    sensor = FirebaseSensorService();
    try {
      await NotificationService.init();
    } catch (error) {
      // The alarm screen and its sound also work without notifications.
      debugPrint('Notifications not available: $error');
    }
  }

  runApp(SeismicMonitoringApp(sensor: sensor, lang: lang));

  if (sensor != null) {
    // Not awaited: the app must not wait for the answer.
    NotificationService.requestPermission().catchError(
      (Object error) => debugPrint('Notification permission: $error'),
    );
  }
}

Future<void> _openStorage() async {
  try {
    await Hive.initFlutter();
    // Older versions kept readings here, mixed with made-up demo readings.
    await Hive.deleteBoxFromDisk('seismic_data_box');
  } catch (error) {
    debugPrint('Storage not available: $error');
  }
}

class SeismicMonitoringApp extends StatelessWidget {
  /// Null when the build has no Firebase settings: the app then says so. It
  /// never shows made-up data.
  final SensorService? sensor;
  final LangController lang;

  const SeismicMonitoringApp({
    super.key,
    required this.sensor,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    final service = sensor;
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: lang),
        if (service != null) ...[
          ChangeNotifierProvider(create: (_) => SeismicProvider(service)),
          ChangeNotifierProvider(create: (_) => WaveProvider(service)),
        ],
      ],
      child: MaterialApp(
        title: 'Seismic Monitoring',
        theme: AppTheme.lightTheme,
        debugShowCheckedModeBanner: false,
        builder: service == null
            ? null
            : (context, child) => AlarmOverlay(child: child!),
        home: service == null ? const SetupScreen() : const MainNavigation(),
      ),
    );
  }
}
