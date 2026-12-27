import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/seismic_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../shared/widgets/stat_card.dart';

/// The same cards as the node's dashboard and the web app: four on the public
/// page, six for administrators.
class KpiGrid extends StatelessWidget {
  final bool admin;
  const KpiGrid({super.key, this.admin = false});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SeismicProvider>();
    final peis = provider.currentPeis;
    final pga = provider.isSensorAvailable ? provider.currentData?.pga : null;
    final top = provider.strongestEvent;
    final last = provider.lastEvent;
    final live = provider.isSensorAvailable;
    return StatGrid(
      wideColumns: admin ? 3 : 4,
      stats: [
        Stat(
          'Current Intensity',
          peis?.label ?? '-',
          peis?.name ??
              (live ? 'Waiting for PGA from the node' : 'No live reading'),
          Icons.vibration_rounded,
          peis?.color ?? AppColors.secondaryText,
          info: 'peis',
        ),
        Stat(
          'Ground Acceleration (PGA)',
          pga?.toStringAsFixed(2) ?? '-',
          'gal · gravity removed',
          Icons.show_chart_rounded,
          peis?.color ?? AppColors.primaryBlue,
          info: 'pga',
        ),
        Stat(
          'Strongest Event',
          top?.peisInfo.label ?? (provider.eventsLoaded ? 'None' : '-'),
          top == null
              ? (provider.eventsLoaded
                    ? 'No earthquake detected yet'
                    : 'Loading events…')
              : 'PGA ${top.pga.toStringAsFixed(1)} gal · '
                    '${formatDate(top.start)} ${formatHourMinute(top.start)}',
          Icons.trending_up_rounded,
          top?.peisInfo.color ?? AppColors.secondaryText,
          info: 'peak',
        ),
        if (admin) ...[
          Stat(
            'Total Events',
            provider.eventsLoaded ? '${provider.events.length}' : '-',
            'Detected by the node',
            Icons.storage_rounded,
            AppColors.primaryBlue,
            info: 'events',
          ),
          Stat(
            'Last Event',
            last == null ? '-' : formatTime(last.start),
            last == null
                ? 'No events recorded'
                : '${formatDate(last.start)} · ${last.peisInfo.label}',
            Icons.schedule_rounded,
            AppColors.accent,
            info: 'event',
          ),
        ],
        Stat(
          'System Health',
          live ? 'ONLINE' : 'OFFLINE',
          live
              ? 'Last reading ${formatTime(provider.lastReadingAt!)}'
              : 'No new readings',
          Icons.sensors_rounded,
          live ? AppColors.normalGreen : AppColors.criticalRed,
          info: 'health',
        ),
      ],
    );
  }
}
