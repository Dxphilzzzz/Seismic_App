import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../../core/providers/seismic_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/custom_card.dart';

class SolarBatteryPanel extends StatelessWidget {
  const SolarBatteryPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SeismicProvider>(
      builder: (context, provider, child) {
        final health = provider.currentHealth;
        return Row(
          children: [
            Expanded(
              child: _HealthCard(
                title: 'Battery',
                value: health == null
                    ? '--'
                    : '${health.batteryPercentage.toStringAsFixed(0)}%',
                icon: Icons.battery_charging_full,
                color: AppColors.normalGreen,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _HealthCard(
                title: 'Solar input',
                value: health == null
                    ? '--'
                    : '${health.solarInputPower.toStringAsFixed(1)} W',
                icon: Icons.wb_sunny_rounded,
                color: AppColors.warningYellow,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _HealthCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _HealthCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return CustomCard(
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
