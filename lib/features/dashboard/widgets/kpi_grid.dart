import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/seismic_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../shared/widgets/stat_card.dart';

/// The same four cards as the node's public page and the web app.
class KpiGrid extends StatelessWidget {
  const KpiGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SeismicProvider>();
    final peis = provider.currentPeis;
    final pga = provider.isSensorAvailable ? provider.currentData?.pga : null;
    final top = provider.strongestEvent;
    final live = provider.isSensorAvailable;
    return StatGrid(
      wideColumns: 4,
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
