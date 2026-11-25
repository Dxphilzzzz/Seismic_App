import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/firebase/firebase_configuration.dart';
import 'core/theme/app_theme.dart';
import 'shared/widgets/bottom_nav_bar.dart';
import 'services/storage_service.dart';
import 'services/notification_service.dart';
import 'services/mock_sensor_service.dart';
import 'services/firebase_sensor_service.dart';
import 'services/sensor_service.dart';
import 'core/providers/seismic_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (FirebaseConfiguration.isConfigured) {
    await Firebase.initializeApp(options: FirebaseConfiguration.options);
    await FirebaseConfiguration.configureEmulators();
  }

  await StorageService.init();
  await NotificationService.init();

  final SensorService sensorService = FirebaseConfiguration.isConfigured
      ? FirebaseSensorService()
      : MockSensorService();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SeismicProvider(sensorService)),
      ],
      child: const SeismicMonitoringApp(),
    ),
  );
}

class SeismicMonitoringApp extends StatelessWidget {
  const SeismicMonitoringApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Seismic Monitoring',
      theme: AppTheme.lightTheme,
      home: const MainNavigation(),
      debugShowCheckedModeBanner: false,
    );
  }
}
