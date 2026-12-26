import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/seismic_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../shared/widgets/custom_card.dart';
import '../../help/help_sheet.dart';

/// PGA of the recent readings (one per 2 s), with the PEIS III (notice) and
/// PEIS IV (alarm) lines.
class TimePatternPanel extends StatefulWidget {
  const TimePatternPanel({super.key});

  @override
  State<TimePatternPanel> createState() => _TimePatternPanelState();
}

class _TimePatternPanelState extends State<TimePatternPanel> {
  // 500 readings at one per 2 s = about 16 minutes.
  static const _options = [1, 5, 10, 15];
  static const _noticeGal = 2.9;
  static const _alarmGal = 12.9;
  int _minutes = 5;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SeismicProvider>();
    final end = provider.lastReadingAt;
    final start = end?.subtract(Duration(minutes: _minutes));
    final readings = [
      for (final r in provider.historicalData)
        if (r.pga != null && !r.timestamp.isBefore(start!)) r,
    ];

    return CustomCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Shaking History',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
              DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: _minutes,
                  isDense: true,
                  borderRadius: BorderRadius.circular(12),
                  items: [
                    for (final m in _options)
                      DropdownMenuItem(value: m, child: Text('$m min')),
                  ],
                  onChanged: (m) => setState(() => _minutes = m!),
                ),
              ),
              const InfoButton('pga'),
            ],
          ),
          const Text(
            'PGA in gal. Dashed lines: PEIS III (notice) and PEIS IV (alarm).',
            style: TextStyle(fontSize: 13, color: AppColors.secondaryText),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 200,
            child: readings.isEmpty
                ? const Center(child: Text('No PGA readings yet'))
                : LineChart(
                    _chart(
                      [
                        for (final r in readings)
                          FlSpot(
                            r.timestamp.millisecondsSinceEpoch.toDouble(),
                            r.pga!,
                          ),
                      ],
                      start!.millisecondsSinceEpoch.toDouble(),
                      end!.millisecondsSinceEpoch.toDouble(),
                    ),
                    duration: Duration.zero,
                  ),
          ),
        ],
      ),
    );
  }

  LineChartData _chart(List<FlSpot> spots, double minX, double maxX) {
    final maxY = math.max(15.0, spots.map((s) => s.y).reduce(math.max) * 1.15);
    const label = TextStyle(fontSize: 11, color: AppColors.secondaryText);
    HorizontalLine line(double y, Color color) =>
        HorizontalLine(y: y, color: color, strokeWidth: 1.5, dashArray: [5, 5]);
    return LineChartData(
      minX: minX,
      maxX: maxX,
      minY: 0,
      maxY: maxY,
      extraLinesData: ExtraLinesData(
        horizontalLines: [
          line(_noticeGal, AppColors.normalGreen),
          line(_alarmGal, AppColors.warningYellow),
        ],
      ),
      gridData: FlGridData(
        drawVerticalLine: false,
        horizontalInterval: maxY / 3,
        getDrawingHorizontalLine: (_) =>
            const FlLine(color: AppColors.border, strokeWidth: 1),
      ),
      borderData: FlBorderData(show: false),
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          getTooltipItems: (touched) => [
            for (final s in touched)
              LineTooltipItem(
                '${formatTime(DateTime.fromMillisecondsSinceEpoch(s.x.round()))}'
                '\n${s.y.toStringAsFixed(2)} gal',
                const TextStyle(color: Colors.white, fontSize: 13),
              ),
          ],
        ),
      ),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(),
        rightTitles: const AxisTitles(),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 36,
            interval: maxY / 3,
            getTitlesWidget: (v, _) =>
                Text(v.toStringAsFixed(v < 100 ? 1 : 0), style: label),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 26,
            interval: (maxX - minX) / 3,
            minIncluded: false,
            maxIncluded: false,
            getTitlesWidget: (v, _) => Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                formatTime(DateTime.fromMillisecondsSinceEpoch(v.round())),
                style: label,
              ),
            ),
          ),
        ),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          color: AppColors.accent,
          barWidth: 2,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(
            show: true,
            color: AppColors.accent.withValues(alpha: 0.12),
          ),
        ),
      ],
    );
  }
}
