import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../models/node_report.dart';
import '../../help/help_sheet.dart';
import '../widgets/node_status_panel.dart';

/// "Period Comparison", as on the node's dashboard (SummaryView.js): one card
/// per day, month or year, newest first.
class AdminPeriodsScreen extends StatefulWidget {
  final ValueListenable<NodeReportState> report;
  const AdminPeriodsScreen({super.key, required this.report});

  @override
  State<AdminPeriodsScreen> createState() => _AdminPeriodsScreenState();
}

class _AdminPeriodsScreenState extends State<AdminPeriodsScreen> {
  String _period = 'month';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Period Comparison'),
        actions: const [InfoButton('summary')],
      ),
      body: ValueListenableBuilder(
        valueListenable: widget.report,
        builder: (context, state, _) {
          final rows = state.report?.periods(_period) ?? const [];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Compare days, months or years. "Per 30 days" adjusts for time '
                'the node was not recording.',
                style: TextStyle(fontSize: 13, color: AppColors.secondaryText),
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: AppColors.accent,
                  selectedForegroundColor: Colors.white,
                  side: const BorderSide(color: AppColors.border),
                ),
                segments: const [
                  ButtonSegment(value: 'day', label: Text('Day')),
                  ButtonSegment(value: 'month', label: Text('Month')),
                  ButtonSegment(value: 'year', label: Text('Year')),
                ],
                selected: {_period},
                onSelectionChanged: (s) => setState(() => _period = s.first),
              ),
              const SizedBox(height: 12),
              if (rows.isEmpty)
                EmptyCard(
                  !state.loaded
                      ? 'Loading…'
                      : state.report?.summary == null
                      ? 'The node does not send its period summary yet.'
                      : 'No recorded hours yet.',
                ),
              for (final r in rows) _PeriodCard(r),
            ],
          );
        },
      ),
    );
  }
}

class _PeriodCard extends StatelessWidget {
  final Map<String, dynamic> row;
  const _PeriodCard(this.row);

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelTitle(NodeReport.periodLabel(row['period'])),
            const SizedBox(height: 8),
            TwoColumns([
              ValueTile('Recording', '${formatFixed(row['coverage_pct'], 0)}%'),
              ValueTile('Events', '${row['events'] ?? '-'}'),
              ValueTile(
                'Weak / Moderate / Strong',
                '${row['weak']} / ${row['moderate']} / ${row['strong']}',
              ),
              ValueTile('Per 30 days', formatFixed(row['events_per_30d'], 1)),
              ValueTile(
                'Max (m/s²)',
                formatFixed(row['max_magnitude'], 3),
                color: AppColors.criticalRed,
              ),
              ValueTile(
                'Max PGA (gal)',
                formatFixed(row['max_pga_gal'], 2),
                color: AppColors.warningYellow,
              ),
              ValueTile(
                'Noise (gal)',
                formatFixed(row['noise_gal'], 2),
                color: AppColors.primaryBlue,
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
