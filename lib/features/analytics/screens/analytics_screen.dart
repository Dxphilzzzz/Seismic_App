import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/seismic_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/analytics.dart';
import '../../../core/utils/shaking.dart';
import '../../../models/seismic_data.dart';
import '../../../shared/widgets/custom_card.dart';
import '../../../shared/widgets/stat_card.dart';
import '../../help/help_sheet.dart';
import '../../offline/offline_screen.dart';
import '../widgets/outlook_card.dart';

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Analytics'),
        actions: const [InfoButton('analytics')],
      ),
      body: LiveOnly(
        builder: (context) {
          final provider = context.watch<SeismicProvider>();
          final readings = provider.historicalData;
          final events = provider.events;
          final a = Analytics(readings, events, provider.now);
          final loaded = provider.eventsLoaded;
          String gal(double? v) => v?.toStringAsFixed(2) ?? '-';
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'From the last ${readings.length} readings and '
                '${events.length} detected events',
                style: const TextStyle(color: AppColors.secondaryText),
              ),
              const SizedBox(height: 12),
              StatGrid(
                stats: [
                  Stat(
                    'Average PGA',
                    gal(a.averagePga),
                    'gal',
                    Icons.show_chart_rounded,
                    AppColors.primaryBlue,
                  ),
                  Stat(
                    'Peak PGA',
                    gal(a.peakPga),
                    'gal',
                    Icons.trending_up_rounded,
                    AppColors.criticalRed,
                  ),
                  Stat(
                    'Lowest PGA',
                    gal(a.lowestPga),
                    'gal',
                    Icons.trending_down_rounded,
                    AppColors.normalGreen,
                  ),
                  Stat(
                    'Daily Event Count',
                    loaded ? '${a.lastDay}' : '-',
                    'events / 24 h',
                    Icons.bolt_rounded,
                    AppColors.warningYellow,
                  ),
                  Stat(
                    'Events Per Hour',
                    loaded ? '${a.lastHour}' : '-',
                    'events / last hour',
                    Icons.schedule_rounded,
                    AppColors.accent,
                  ),
                  Stat(
                    'Most Frequent Intensity',
                    a.mostFrequent?.label ?? (loaded ? 'None' : '-'),
                    'of detected events',
                    Icons.sell_outlined,
                    a.mostFrequent?.color ?? AppColors.normalGreen,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _AxesChart(history: readings),
              if (ShakingModel.instance case final model?) ...[
                const SizedBox(height: 16),
                OutlookCard(model.outlook),
              ],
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
          const Row(
            children: [
              Expanded(
                child: Text(
                  'Shaking by Direction (X / Y / Z)',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
              InfoButton('axes'),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'm/s², gravity included · last 100 readings',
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
      isCurved: false,
      color: color,
      barWidth: 2,
      isStrokeCapRound: true,
      dotData: const FlDotData(show: false),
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
