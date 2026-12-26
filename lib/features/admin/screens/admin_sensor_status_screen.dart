import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/seismic_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../dashboard/widgets/sensor_status_panel.dart';

class AdminSensorStatusScreen extends StatelessWidget {
  const AdminSensorStatusScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sensor status')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Consumer<SeismicProvider>(
            builder: (context, provider, child) {
              final isOnline = provider.isSensorAvailable;
              final latest = provider.currentData;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            isOnline
                                ? Icons.check_circle_outline
                                : Icons.warning_amber_outlined,
                            color: isOnline
                                ? AppColors.normalGreen
                                : AppColors.warningYellow,
                          ),
                          const SizedBox(width: 10),
                          Text(isOnline ? 'Online' : 'Offline'),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        latest == null
                            ? 'No readings received yet.'
                            : 'Latest reading: ${latest.pga?.toStringAsFixed(2) ?? '-'} gal, total acceleration ${latest.intensity.toStringAsFixed(2)} m/s², ${formatDateTime(latest.timestamp)}',
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Current sensor provider: ${provider.sensorSource}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (provider.sensorError != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Sensor error: ${provider.sensorError}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.error,
                              ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          const SensorStatusPanel(),
        ],
      ),
    );
  }
}
