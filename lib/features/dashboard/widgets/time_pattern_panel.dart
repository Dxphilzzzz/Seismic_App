import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/custom_card.dart';
import '../../../../core/providers/seismic_provider.dart';

class TimePatternPanel extends StatelessWidget {
  const TimePatternPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.show_chart, color: AppColors.primaryText),
              const SizedBox(width: 8),
              Text(
                'Live Seismograph',
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 200,
            child: Consumer<SeismicProvider>(
              builder: (context, provider, child) {
                final history = provider.historicalData;

                if (history.isEmpty) {
                  return const Center(
                    child: Text("Waiting for sensor data..."),
                  );
                }

                final readings = history.length > 100
                    ? history.sublist(history.length - 100)
                    : history;
                final spots = [
                  for (var i = 0; i < readings.length; i++)
                    FlSpot(i.toDouble(), readings[i].intensity),
                ];
                final maxMagnitude = readings
                    .map((reading) => reading.intensity)
                    .reduce((a, b) => a > b ? a : b);
                final chartMaxY = math
                    .max(13.0, maxMagnitude * 1.15)
                    .toDouble();
                final chartMaxX = math
                    .max(1.0, (readings.length - 1).toDouble())
                    .toDouble();

                return LineChart(
                  LineChartData(
                    minX: 0,
                    maxX: chartMaxX,
                    minY: 0,
                    maxY: chartMaxY,
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: chartMaxY / 4,
                      getDrawingHorizontalLine: (value) {
                        return FlLine(
                          color: AppColors.secondaryText.withValues(alpha: 0.2),
                          strokeWidth: 1,
                        );
                      },
                    ),
                    titlesData: FlTitlesData(
                      show: true,
                      rightTitles: AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      topTitles: AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 40,
                          interval: chartMaxY / 4,
                          getTitlesWidget: (value, meta) {
                            return Text(
                              value.toStringAsFixed(1),
                              style: Theme.of(context).textTheme.bodySmall,
                            );
                          },
                        ),
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    lineBarsData: [
                      LineChartBarData(
                        spots: [FlSpot(0, 10.5), FlSpot(chartMaxX, 10.5)],
                        isCurved: false,
                        color: AppColors.warningYellow,
                        barWidth: 1,
                        dotData: const FlDotData(show: false),
                        dashArray: [5, 5],
                      ),
                      LineChartBarData(
                        spots: [FlSpot(0, 12), FlSpot(chartMaxX, 12)],
                        isCurved: false,
                        color: AppColors.criticalRed,
                        barWidth: 1,
                        dotData: const FlDotData(show: false),
                        dashArray: [5, 5],
                      ),
                      LineChartBarData(
                        spots: spots,
                        isCurved: true,
                        color: AppColors.primaryBlue,
                        barWidth: 3,
                        isStrokeCapRound: true,
                        dotData: const FlDotData(show: false),
                        belowBarData: BarAreaData(
                          show: true,
                          color: AppColors.primaryBlue.withValues(alpha: 0.2),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Consumer<SeismicProvider>(
            builder: (context, provider, child) {
              return Text(
                'Last ${provider.historicalData.length > 100 ? 100 : provider.historicalData.length} readings · '
                '${provider.trendStatus} trend · thresholds at 10.5 and 12 m/s²',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: provider.trendStatus == 'Stable'
                      ? AppColors.normalGreen
                      : AppColors.warningYellow,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
