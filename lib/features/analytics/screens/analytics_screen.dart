import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../../core/providers/seismic_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../models/seismic_data.dart';
import '../../../../shared/widgets/custom_card.dart';

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Analytics')),
      body: Consumer<SeismicProvider>(
        builder: (context, provider, child) {
          final history = provider.historicalData;
          final now = DateTime.now();
          final today = _countWithin(history, now, const Duration(hours: 24));
          final hour = _countWithin(history, now, const Duration(hours: 1));
          final average = history.isEmpty
              ? 0.0
              : history
                        .map((reading) => reading.intensity)
                        .reduce((a, b) => a + b) /
                    history.length;
          final peak = history.isEmpty
              ? 0.0
              : history
                    .map((reading) => reading.intensity)
                    .reduce((a, b) => a > b ? a : b);
          final lowest = history.isEmpty
              ? 0.0
              : history
                    .map((reading) => reading.intensity)
                    .reduce((a, b) => a < b ? a : b);
          final frequentLevel = _mostFrequentLevel(history);

          final stats = [
            _Stat(
              'Average magnitude',
              history.isEmpty ? '--' : average.toStringAsFixed(3),
              'm/s²',
              Icons.show_chart_rounded,
              AppColors.primaryBlue,
            ),
            _Stat(
              'Peak magnitude',
              history.isEmpty ? '--' : peak.toStringAsFixed(3),
              'm/s²',
              Icons.trending_up_rounded,
              AppColors.criticalRed,
            ),
            _Stat(
              'Lowest magnitude',
              history.isEmpty ? '--' : lowest.toStringAsFixed(3),
              'm/s²',
              Icons.trending_down_rounded,
              AppColors.normalGreen,
            ),
            _Stat(
              'Daily event count',
              today.toString(),
              'events / 24h',
              Icons.bolt_rounded,
              AppColors.warningYellow,
            ),
            _Stat(
              'Events per hour',
              hour.toString(),
              'events / hr',
              Icons.schedule_rounded,
              const Color(0xFF8B5CF6),
            ),
            _Stat(
              'Most frequent',
              frequentLevel,
              'intensity level',
              Icons.sell_outlined,
              AppColors.normalGreen,
            ),
          ];

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Analytics summary',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Computed from ${history.length} recorded readings',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  _TrendBadge(trend: provider.trendStatus),
                ],
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 600 ? 3 : 2;
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: stats.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      mainAxisExtent: 126,
                    ),
                    itemBuilder: (context, index) =>
                        _StatCard(stat: stats[index]),
                  );
                },
              ),
              const SizedBox(height: 18),
              _AxesChart(history: history),
            ],
          );
        },
      ),
    );
  }
}

class _AxesChart extends StatelessWidget {
  final List<SeismicData> history;

  const _AxesChart({required this.history});

  @override
  Widget build(BuildContext context) {
    final readings = history.length > 100
        ? history.sublist(history.length - 100)
        : history;

    return CustomCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Acceleration axes',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'MPU6050 X, Y, and Z readings · last 100 samples',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 250,
            child: readings.isEmpty
                ? const Center(child: Text('Waiting for sensor data...'))
                : _buildChart(readings),
          ),
          const SizedBox(height: 12),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _Legend(color: AppColors.primaryBlue, label: 'X'),
              SizedBox(width: 20),
              _Legend(color: AppColors.normalGreen, label: 'Y'),
              SizedBox(width: 20),
              _Legend(color: AppColors.warningYellow, label: 'Z'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChart(List<SeismicData> readings) {
    final values = readings.expand(
      (reading) => [reading.x, reading.y, reading.z],
    );
    final minimum = math
        .min(-1.0, values.reduce((a, b) => a < b ? a : b))
        .toDouble();
    final maximum = math
        .max(1.0, values.reduce((a, b) => a > b ? a : b))
        .toDouble();
    final range = maximum - minimum;
    final maxX = math.max(1, readings.length - 1).toDouble();

    List<FlSpot> axisSpots(double Function(SeismicData) selector) => [
      for (var index = 0; index < readings.length; index++)
        FlSpot(index.toDouble(), selector(readings[index])),
    ];

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: maxX,
        minY: minimum,
        maxY: maximum,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: range / 4,
          getDrawingHorizontalLine: (value) =>
              FlLine(color: AppColors.border, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 38,
              getTitlesWidget: (value, meta) => Text(
                value.toStringAsFixed(1),
                style: const TextStyle(
                  color: AppColors.secondaryText,
                  fontSize: 10,
                ),
              ),
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          _axisLine(axisSpots((reading) => reading.x), AppColors.primaryBlue),
          _axisLine(axisSpots((reading) => reading.y), AppColors.normalGreen),
          _axisLine(axisSpots((reading) => reading.z), AppColors.warningYellow),
        ],
      ),
    );
  }

  LineChartBarData _axisLine(List<FlSpot> spots, Color color) {
    return LineChartBarData(
      spots: spots,
      isCurved: true,
      color: color,
      barWidth: 2,
      isStrokeCapRound: true,
      dotData: const FlDotData(show: false),
    );
  }
}

class _Stat {
  final String label;
  final String value;
  final String unit;
  final IconData icon;
  final Color color;

  const _Stat(this.label, this.value, this.unit, this.icon, this.color);
}

class _StatCard extends StatelessWidget {
  final _Stat stat;

  const _StatCard({required this.stat});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(stat.icon, size: 18, color: stat.color),
            const Spacer(),
            Text(
              stat.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: AppColors.secondaryText),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                stat.value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: stat.color,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            Text(
              stat.unit,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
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

class _TrendBadge extends StatelessWidget {
  final String trend;

  const _TrendBadge({required this.trend});

  @override
  Widget build(BuildContext context) {
    final color = trend == 'Dangerous'
        ? AppColors.criticalRed
        : trend == 'Rising'
        ? AppColors.warningYellow
        : AppColors.normalGreen;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            trend == 'Stable' ? Icons.trending_flat : Icons.trending_up,
            color: color,
            size: 15,
          ),
          const SizedBox(width: 5),
          Text(
            trend,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;

  const _Legend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

String _mostFrequentLevel(List<SeismicData> history) {
  if (history.isEmpty) return '--';
  final counts = <String, int>{};
  for (final reading in history) {
    final level = switch (reading.level) {
      AlertLevel.normal => 'WEAK',
      AlertLevel.moderate || AlertLevel.high => 'MODERATE',
      AlertLevel.critical => 'STRONG',
    };
    counts.update(level, (count) => count + 1, ifAbsent: () => 1);
  }
  return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
}

int _countWithin(List<SeismicData> history, DateTime now, Duration window) {
  return history.where((reading) {
    final age = now.difference(reading.timestamp);
    return age >= Duration.zero && age < window;
  }).length;
}
