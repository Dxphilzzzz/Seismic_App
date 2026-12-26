import 'package:material_ui/material_ui.dart';

import '../../../core/constants/ui_constants.dart';
import '../../admin/screens/admin_login_screen.dart';
import '../../dashboard/widgets/sensor_status_panel.dart';
import '../../help/help_sheet.dart';

class SystemScreen extends StatelessWidget {
  const SystemScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('System Health'),
        actions: const [InfoButton('health')],
      ),
      body: ListView(
        padding: const EdgeInsets.all(UiConstants.defaultPadding),
        children: [
          const SensorStatusPanel(),
          const SizedBox(height: UiConstants.defaultPadding),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AdminLoginScreen()),
            ),
            icon: const Icon(Icons.admin_panel_settings_outlined),
            label: const Text('Administrator login'),
          ),
        ],
      ),
    );
  }
}
