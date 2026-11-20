import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../../core/providers/seismic_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/custom_card.dart';

class SensorStatusPanel extends StatelessWidget {
  const SensorStatusPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SeismicProvider>(
      builder: (context, provider, child) {
        final isOnline = provider.currentHealth != null;
        return CustomCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sensor status',
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              _SensorRow(
                name: 'MPU6050 accelerometer',
                status: isOnline ? 'Online' : 'Waiting',
                isActive: isOnline,
              ),
              const SizedBox(height: 12),
              _SensorRow(
                name: 'Data stream',
                status: isOnline ? 'Active' : 'No readings',
                isActive: isOnline,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SensorRow extends StatelessWidget {
  final String name;
  final String status;
  final bool isActive;

  const _SensorRow({
    required this.name,
    required this.status,
    required this.isActive,
  });

  @override
  Widget build(BuildContext context) {
    final color = isActive ? AppColors.normalGreen : AppColors.secondaryText;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            name,
            style: Theme.of(context).textTheme.bodyMedium,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Text(
            status,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}
