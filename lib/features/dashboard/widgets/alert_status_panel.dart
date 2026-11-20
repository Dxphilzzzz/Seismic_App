import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../../core/providers/seismic_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../models/seismic_data.dart';

class AlertStatusPanel extends StatelessWidget {
  const AlertStatusPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SeismicProvider>(
      builder: (context, provider, child) {
        final level = provider.currentData?.level ?? AlertLevel.normal;
        final isAlert = provider.isAlertActive;
        final Color color;
        final IconData icon;
        final String title;
        final String subtitle;

        switch (level) {
          case AlertLevel.critical:
            color = AppColors.criticalRed;
            icon = Icons.shield_rounded;
            title = 'STRONG INTENSITY';
            subtitle = isAlert
                ? 'Strong seismic activity detected. Follow your local safety guidance.'
                : 'Strong seismic activity detected.';
          case AlertLevel.high:
          case AlertLevel.moderate:
            color = AppColors.warningYellow;
            icon = Icons.warning_amber_rounded;
            title = 'MODERATE INTENSITY';
            subtitle = 'Moderate seismic activity detected. Stay alert.';
          case AlertLevel.normal:
            color = AppColors.normalGreen;
            icon = Icons.check_circle_outline_rounded;
            title = 'SYSTEM NORMAL';
            subtitle = 'No significant seismic activity detected.';
        }

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: color.withValues(alpha: 0.2)),
                      ),
                      child: Icon(icon, color: color),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  color: color,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.4,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: AppColors.secondaryText),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'MAGNITUDE',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: AppColors.secondaryText,
                                letterSpacing: 0.6,
                                fontSize: 9,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          provider.currentData?.intensity.toStringAsFixed(2) ??
                              '--',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: color,
                                fontWeight: FontWeight.w800,
                                fontFamily: 'monospace',
                              ),
                        ),
                      ],
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1),
                ),
                Row(
                  children: [
                    _ThresholdLabel(
                      label: 'WEAK',
                      range: '< 10.5',
                      color: AppColors.normalGreen,
                      active: level == AlertLevel.normal,
                    ),
                    const SizedBox(width: 7),
                    _ThresholdLabel(
                      label: 'MODERATE',
                      range: '10.5 – 12',
                      color: AppColors.warningYellow,
                      active:
                          level == AlertLevel.moderate ||
                          level == AlertLevel.high,
                    ),
                    const SizedBox(width: 7),
                    _ThresholdLabel(
                      label: 'STRONG',
                      range: '≥ 12',
                      color: AppColors.criticalRed,
                      active: level == AlertLevel.critical,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ThresholdLabel extends StatelessWidget {
  final String label;
  final String range;
  final Color color;
  final bool active;

  const _ThresholdLabel({
    required this.label,
    required this.range,
    required this.color,
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: active ? color.withValues(alpha: 0.08) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: active ? color.withValues(alpha: 0.25) : AppColors.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: active ? color : AppColors.secondaryText,
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.2,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              range,
              maxLines: 1,
              style: const TextStyle(
                color: AppColors.secondaryText,
                fontSize: 9,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
