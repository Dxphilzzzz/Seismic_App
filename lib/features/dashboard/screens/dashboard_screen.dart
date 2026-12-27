import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/ui_constants.dart';
import '../../../core/providers/seismic_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../i18n/app_texts.dart';
import '../../../shared/widgets/language_menu.dart';
import '../../../shared/widgets/location_chip.dart';
import '../../announcements/widgets/announcement_feed.dart';
import '../../help/help_sheet.dart';
import '../../offline/offline_screen.dart';
import '../widgets/kpi_grid.dart';
import '../widgets/seismograph_panel.dart';
import '../widgets/status_hero.dart';
import '../widgets/time_pattern_panel.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: UiConstants.defaultPadding);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Seismic'),
        actions: [
          const _LiveBadge(),
          const LanguageMenu(),
          IconButton(
            onPressed: () => showHelp(context),
            tooltip: context.tr('help'),
            icon: const Icon(Icons.help_outline_rounded),
          ),
        ],
      ),
      body: LiveOnly(
        footer: const AnnouncementFeed(limit: 3),
        builder: (context) => ListView(
          padding: const EdgeInsets.all(UiConstants.defaultPadding),
          children: [
            const LocationChip(),
            // "Right now" needs a live reading, not a past one.
            if (context.select<SeismicProvider, bool>(
              (p) => p.isSensorAvailable,
            )) ...const [StatusHero(), gap],
            const KpiGrid(),
            gap,
            const SeismographPanel(),
            gap,
            const TimePatternPanel(),
            gap,
            const AnnouncementFeed(limit: 3),
          ],
        ),
      ),
    );
  }
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge();

  @override
  Widget build(BuildContext context) {
    final live = context.select<SeismicProvider, bool>(
      (p) => p.isSensorAvailable,
    );
    final loading = context.select<SeismicProvider, bool>((p) => p.isLoading);
    final color = live ? AppColors.normalGreen : AppColors.secondaryText;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(Icons.circle, size: 8, color: color),
          const SizedBox(width: 6),
          Text(
            live
                ? 'LIVE'
                : loading
                ? '…'
                : 'OFFLINE',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
