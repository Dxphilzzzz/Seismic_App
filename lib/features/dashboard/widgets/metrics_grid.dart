import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../../core/providers/seismic_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../models/seismic_data.dart';

class MetricsGrid extends StatelessWidget {
  const MetricsGrid({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SeismicProvider>(
      builder: (context, provider, child) {
        final data = provider.currentData;
        final health = provider.currentHealth;
        final history = provider.historicalData;
        final peak = history.isEmpty
            ? 0.0
            : history
                  .map((reading) => reading.intensity)
                  .reduce((a, b) => a > b ? a : b);
        final level = _statusFor(data?.level);
        final statusColor = _colorFor(data?.level);
        final lastEvent = data == null
            ? 'Waiting for readings'
            : '${_twoDigits(data.timestamp.hour)}:${_twoDigits(data.timestamp.minute)}';
        final lastEventDate = data == null
            ? 'No data received'
            : '${_twoDigits(data.timestamp.month)}/${_twoDigits(data.timestamp.day)}/${data.timestamp.year}';

        final metrics = [
          _Metric(
            title: 'Current magnitude',
            value: data?.intensity.toStringAsFixed(3) ?? '--',
            subtitle: 'm/s²',
            icon: Icons.show_chart_rounded,
            color: statusColor,
          ),
          _Metric(
            title: 'Current intensity',
            value: level,
            subtitle: 'Seismic level',
            icon: Icons.warning_amber_rounded,
            color: statusColor,
          ),
          _Metric(
            title: 'Peak magnitude',
            value: history.isEmpty ? '--' : peak.toStringAsFixed(3),
            subtitle: 'Latest ${history.length} readings',
            icon: Icons.trending_up_rounded,
            color: AppColors.warningYellow,
          ),
          _Metric(
            title: 'Total events',
            value: history.length.toString(),
            subtitle: 'Stored readings',
            icon: Icons.storage_rounded,
            color: AppColors.primaryBlue,
          ),
          _Metric(
            title: 'Last update',
            value: lastEvent,
            subtitle: lastEventDate,
            icon: Icons.schedule_rounded,
            color: const Color(0xFF8B5CF6),
          ),
          _Metric(
            title: 'System health',
            value: health == null ? 'WAITING' : 'ONLINE',
            subtitle: health == null
                ? 'Sensor not detected'
                : 'Sensor feed active',
            icon: Icons.sensors_rounded,
            color: health == null
                ? AppColors.secondaryText
                : AppColors.normalGreen,
          ),
        ];

        return LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 6
                : constraints.maxWidth >= 560
                ? 3
                : 2;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: metrics.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: 142,
              ),
              itemBuilder: (context, index) =>
                  _MetricCard(metric: metrics[index]),
            );
          },
        );
      },
    );
  }
}

class _Metric {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _Metric({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });
}

class _MetricCard extends StatelessWidget {
  final _Metric metric;

  const _MetricCard({required this.metric});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: metric.color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(metric.icon, size: 17, color: metric.color),
                ),
                const Spacer(),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: metric.color,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              metric.title.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppColors.secondaryText,
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.65,
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                metric.value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: metric.color,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            Text(
              metric.subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppColors.secondaryText,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _statusFor(AlertLevel? level) {
  switch (level) {
    case AlertLevel.moderate:
    case AlertLevel.high:
      return 'MODERATE';
    case AlertLevel.critical:
      return 'STRONG';
    case AlertLevel.normal:
    case null:
      return 'WEAK';
  }
}

Color _colorFor(AlertLevel? level) {
  switch (level) {
    case AlertLevel.moderate:
    case AlertLevel.high:
      return AppColors.warningYellow;
    case AlertLevel.critical:
      return AppColors.criticalRed;
    case AlertLevel.normal:
    case null:
      return AppColors.normalGreen;
  }
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');
