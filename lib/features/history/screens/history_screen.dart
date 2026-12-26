import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/seismic_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/intensity.dart';
import '../../../models/seismic_data.dart';
import '../../../shared/widgets/bantay.dart';
import '../../help/help_sheet.dart';

/// The earthquakes that the node detected (Firebase /events), newest first.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  static const _filters = {
    null: 'All levels',
    PeisTone.weak: 'PEIS I–III',
    PeisTone.moderate: 'PEIS IV–V',
    PeisTone.strong: 'PEIS VI+',
  };
  PeisTone? _filter;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SeismicProvider>();
    final all = provider.events;
    final events = [
      for (final e in all.reversed)
        if (_filter == null || e.peisInfo.tone == _filter) e,
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Event Log'),
        actions: [
          const InfoButton('event'),
          IconButton(
            tooltip: 'Copy events as CSV',
            onPressed: events.isEmpty ? null : () => _copyCsv(events),
            icon: const Icon(Icons.copy_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    provider.eventsLoaded
                        ? '${events.length} of ${all.length} events'
                        : 'Events',
                    style: const TextStyle(color: AppColors.secondaryText),
                  ),
                ),
                DropdownButton<PeisTone?>(
                  value: _filter,
                  underline: const SizedBox.shrink(),
                  borderRadius: BorderRadius.circular(12),
                  items: [
                    for (final f in _filters.entries)
                      DropdownMenuItem(value: f.key, child: Text(f.value)),
                  ],
                  onChanged: (value) => setState(() => _filter = value),
                ),
              ],
            ),
          ),
          Expanded(
            child: events.isEmpty
                ? _Empty(loaded: provider.eventsLoaded, any: all.isNotEmpty)
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    itemCount: events.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _EventCard(events[i]),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _copyCsv(List<SeismicEvent> events) async {
    final rows = [
      'Started,PEIS,PGA (gal),Duration (s),Total accel. (m/s2),X,Y,Z,App status',
      for (final e in events)
        [
          e.start.toUtc().toIso8601String(),
          e.peisInfo.roman,
          e.pga.toStringAsFixed(3),
          (e.duration.inMilliseconds / 1000).toStringAsFixed(1),
          for (final v in [e.magnitude, e.x, e.y, e.z]) v.toStringAsFixed(4),
          e.status,
        ].join(','),
    ];
    await Clipboard.setData(ClipboardData(text: rows.join('\n')));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${events.length} events copied as CSV')),
    );
  }
}

class _EventCard extends StatelessWidget {
  final SeismicEvent event;
  const _EventCard(this.event);

  @override
  Widget build(BuildContext context) {
    final peis = event.peisInfo;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.circle, size: 14, color: peis.color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${peis.label} · ${peis.name}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(formatDateTime(event.start)),
            const SizedBox(height: 6),
            Text(
              'PGA ${event.pga.toStringAsFixed(1)} gal · '
              '${(event.duration.inMilliseconds / 1000).toStringAsFixed(1)} s',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(
              'Total ${event.magnitude.toStringAsFixed(2)} · '
              'X ${event.x.toStringAsFixed(2)} · '
              'Y ${event.y.toStringAsFixed(2)} · '
              'Z ${event.z.toStringAsFixed(2)} m/s²',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.secondaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final bool loaded;
  final bool any;
  const _Empty({required this.loaded, required this.any});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            Bantay(loaded ? BantayPose.calm : BantayPose.wait, size: 120),
            const SizedBox(height: 16),
            Text(
              !loaded
                  ? 'Waiting for the event list…'
                  : any
                  ? 'No events at this level'
                  : 'No earthquakes detected yet. All quiet.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
