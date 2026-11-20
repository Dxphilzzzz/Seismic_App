import 'package:material_ui/material_ui.dart';
import '../../../../core/constants/ui_constants.dart';
import '../../dashboard/widgets/sensor_status_panel.dart';
import '../../dashboard/widgets/solar_battery_panel.dart';

class SystemScreen extends StatelessWidget {
  const SystemScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('System Health')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(UiConstants.defaultPadding),
        child: Column(
          children: [
            const SolarBatteryPanel(),
            const SizedBox(height: UiConstants.defaultPadding),
            const SensorStatusPanel(),
          ],
        ),
      ),
    );
  }
}
