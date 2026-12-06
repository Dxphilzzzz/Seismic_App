import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/custom_card.dart';
import '../../../../core/providers/seismic_provider.dart';

class TimePatternPanel extends StatelessWidget {
  const TimePatternPanel({super.key});

  static const Duration timeWidth = Duration(minutes: 10);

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
              Expanded(
                child: Text(
                  'Live Seismograph',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              Text(
                'Time width: 10 mins',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.secondaryText,
                  fontWeight: FontWeight.w600,
                ),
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

                final latestTimestamp = history
                    .map((reading) => reading.timestamp)
                    .reduce((a, b) => a.isAfter(b) ? a : b);
                final chartEnd = latestTimestamp;
                final chartStart = chartEnd.subtract(timeWidth);
                final readings = history
                    .where(
                      (reading) =>
                          !reading.timestamp.isBefore(chartStart) &&
                          !reading.timestamp.isAfter(chartEnd),
                    )
                    .toList()
                  ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
                final spots = [
                  for (final reading in readings)
                    FlSpot(
                      reading.timestamp.millisecondsSinceEpoch.toDouble(),
                      reading.intensity,
                    ),
                ];
                final maxMagnitude = readings
                    .map((reading) => reading.intensity)
                    .reduce((a, b) => a > b ? a : b);
                final chartMaxY = math
                    .max(13.0, maxMagnitude * 1.15)
                    .toDouble();
                final chartMinX = chartStart.millisecondsSinceEpoch.toDouble();
                final chartMaxX = chartEnd.millisecondsSinceEpoch.toDouble();
                final chartInterval = timeWidth.inMilliseconds / 4;

                return LineChart(
                  LineChartData(
                    minX: chartMinX,
                    maxX: chartMaxX,
                    minY: 0,
                    maxY: chartMaxY,
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: true,
                      verticalInterval: chartInterval,
                      horizontalInterval: chartMaxY / 4,
                      getDrawingHorizontalLine: (value) {
                        return FlLine(
                          color: AppColors.secondaryText.withValues(alpha: 0.2),
                          strokeWidth: 1,
                        );
                      },
                      getDrawingVerticalLine: (value) {
                        return FlLine(
                          color: AppColors.secondaryText.withValues(alpha: 0.12),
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
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 28,
                          interval: chartInterval,
                          getTitlesWidget: (value, meta) {
                            final time = DateTime.fromMillisecondsSinceEpoch(
                              value.round(),
                            ).toLocal();
                            return Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                '${_twoDigits(time.hour)}:${_twoDigits(time.minute)}',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: AppColors.secondaryText,
                                      fontSize: 9,
                                    ),
                              ),
                            );
                          },
                        ),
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
                        spots: [
                          FlSpot(chartMinX, 10.5),
                          FlSpot(chartMaxX, 10.5),
                        ],
                        isCurved: false,
                        color: AppColors.warningYellow,
                        barWidth: 1,
                        dotData: const FlDotData(show: false),
                        dashArray: [5, 5],
                      ),
                      LineChartBarData(
                        spots: [FlSpot(chartMinX, 12), FlSpot(chartMaxX, 12)],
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
              final latestTimestamp = provider.historicalData.isEmpty
                  ? null
                  : provider.historicalData
                        .map((reading) => reading.timestamp)
                        .reduce((a, b) => a.isAfter(b) ? a : b);
              final windowStart = latestTimestamp?.subtract(timeWidth);
              final readingCount = provider.historicalData
                  .where(
                    (reading) =>
                        windowStart != null &&
                        latestTimestamp != null &&
                        !reading.timestamp.isBefore(windowStart) &&
                        !reading.timestamp.isAfter(latestTimestamp),
                  )
                  .length;
              return Text(
                'Last $readingCount readings in 10 minutes · '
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

String _twoDigits(int value) => value.toString().padLeft(2, '0');
