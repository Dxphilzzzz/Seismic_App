import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../../core/providers/seismic_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../models/seismic_data.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _filter = 'ALL';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Event log'),
        actions: [
          Consumer<SeismicProvider>(
            builder: (context, provider, child) => IconButton(
              tooltip: 'Copy events as CSV',
              onPressed: provider.historicalData.isEmpty
                  ? null
                  : () => _copyCsv(context, provider.historicalData),
              icon: const Icon(Icons.download_rounded),
            ),
          ),
        ],
      ),
      body: Consumer<SeismicProvider>(
        builder: (context, provider, child) {
          final events = provider.historicalData.reversed.where((event) {
            return _filter == 'ALL' || _statusFor(event.level) == _filter;
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${events.length} of ${provider.historicalData.length} readings',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    DropdownButton<String>(
                      value: _filter,
                      underline: const SizedBox.shrink(),
                      borderRadius: BorderRadius.circular(12),
                      items: const [
                        DropdownMenuItem(
                          value: 'ALL',
                          child: Text('All levels'),
                        ),
                        DropdownMenuItem(value: 'WEAK', child: Text('Weak')),
                        DropdownMenuItem(
                          value: 'MODERATE',
                          child: Text('Moderate'),
                        ),
                        DropdownMenuItem(
                          value: 'STRONG',
                          child: Text('Strong'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _filter = value);
                      },
                    ),
                  ],
                ),
              ),
              Expanded(
                child: events.isEmpty
                    ? _EmptyHistory(
                        hasReadings: provider.historicalData.isNotEmpty,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                        itemCount: events.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 10),
                        itemBuilder: (context, index) =>
                            _EventCard(event: events[index]),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _copyCsv(
    BuildContext context,
    List<SeismicData> readings,
  ) async {
    final rows = <String>[
      'Timestamp,Magnitude,Status,X,Y,Z',
      for (final event in readings.reversed)
        '${event.timestamp.toUtc().toIso8601String()},'
            '${event.intensity.toStringAsFixed(4)},'
            '${_statusFor(event.level)},'
            '${event.x.toStringAsFixed(4)},'
            '${event.y.toStringAsFixed(4)},'
            '${event.z.toStringAsFixed(4)}',
    ];
    await Clipboard.setData(ClipboardData(text: rows.join('\n')));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Event history copied as CSV')),
    );
  }
}

class _EventCard extends StatelessWidget {
  final SeismicData event;

  const _EventCard({required this.event});

  @override
  Widget build(BuildContext context) {
    final color = _colorFor(event.level);
    final time = event.timestamp.toLocal().toString();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    time.length >= 16 ? time.substring(0, 16) : time,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: AppColors.secondaryText,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: color.withValues(alpha: 0.25)),
                  ),
                  child: Text(
                    _statusFor(event.level),
                    style: TextStyle(
                      color: color,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  event.intensity.toStringAsFixed(3),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'monospace',
                  ),
                ),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    'm/s²',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                _AxisValue(
                  label: 'X',
                  value: event.x,
                  color: AppColors.primaryBlue,
                ),
                _AxisValue(
                  label: 'Y',
                  value: event.y,
                  color: AppColors.normalGreen,
                ),
                _AxisValue(
                  label: 'Z',
                  value: event.z,
                  color: AppColors.warningYellow,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AxisValue extends StatelessWidget {
  final String label;
  final double value;
  final Color color;

  const _AxisValue({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      '$label ${value.toStringAsFixed(2)}',
      style: TextStyle(
        color: color,
        fontFamily: 'monospace',
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  final bool hasReadings;

  const _EmptyHistory({required this.hasReadings});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasReadings ? Icons.filter_alt_off_rounded : Icons.sensors_off,
              size: 42,
              color: AppColors.secondaryText,
            ),
            const SizedBox(height: 12),
            Text(
              hasReadings ? 'No readings match this level' : 'No readings yet',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              hasReadings
                  ? 'Try selecting a different intensity filter.'
                  : 'New sensor readings will appear here.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

String _statusFor(AlertLevel level) => switch (level) {
  AlertLevel.normal => 'WEAK',
  AlertLevel.moderate || AlertLevel.high => 'MODERATE',
  AlertLevel.critical => 'STRONG',
};

Color _colorFor(AlertLevel level) => switch (level) {
  AlertLevel.normal => AppColors.normalGreen,
  AlertLevel.moderate || AlertLevel.high => AppColors.warningYellow,
  AlertLevel.critical => AppColors.criticalRed,
};
