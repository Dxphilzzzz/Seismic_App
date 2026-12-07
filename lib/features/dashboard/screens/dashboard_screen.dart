import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../core/providers/seismic_provider.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../announcements/widgets/announcement_feed.dart';
import '../widgets/alert_status_panel.dart';
import '../widgets/decision_logic_panel.dart';
import '../widgets/metrics_grid.dart';
import '../widgets/time_pattern_panel.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const List<String> _locations = ['Mati', 'Banaybanay', 'Lupon'];
  String _selectedLocation = 'Banaybanay';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'SEISMIC MONITORING',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppColors.primaryBlue,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            const Text('Reports'),
          ],
        ),
        actions: [
          Consumer<SeismicProvider>(
            builder: (context, provider, child) {
              final isLive = provider.isSensorAvailable;
              return Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color:
                            (isLive
                                    ? AppColors.normalGreen
                                    : AppColors.secondaryText)
                                .withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color:
                              (isLive
                                      ? AppColors.normalGreen
                                      : AppColors.secondaryText)
                                  .withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: isLive
                                  ? AppColors.normalGreen
                                  : AppColors.secondaryText,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isLive ? 'LIVE' : 'WAITING',
                            style: TextStyle(
                              color: isLive
                                  ? AppColors.normalGreen
                                  : AppColors.secondaryText,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (provider.supportsSimulation) ...[
                      const SizedBox(width: 8),
                      const Text('Demo'),
                      Switch(
                        value: provider.isSimulating,
                        onChanged: provider.toggleEarthquakeSimulation,
                        activeThumbColor: AppColors.criticalRed,
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(UiConstants.defaultPadding),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Text(
                  'Real-time seismic activity',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Live readings from your seismic sensor',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                const Text('test sanji'),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 18,
                      color: AppColors.primaryBlue,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Location',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.secondaryText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: AppColors.primaryBlue.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.primaryBlue.withValues(alpha: 0.2),
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedLocation,
                            isExpanded: true,
                            icon: const Icon(Icons.keyboard_arrow_down_rounded),
                            borderRadius: BorderRadius.circular(12),
                            items: _locations
                                .map(
                                  (location) => DropdownMenuItem(
                                    value: location,
                                    child: Text(location),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _selectedLocation = value);
                              }
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: UiConstants.defaultPadding),
                const AnnouncementFeed(limit: 3),
                const SizedBox(height: UiConstants.defaultPadding),
                const AlertStatusPanel(),
                const SizedBox(height: UiConstants.defaultPadding),
                const MetricsGrid(),
                const SizedBox(height: UiConstants.defaultPadding),
                const TimePatternPanel(),
                const SizedBox(height: UiConstants.defaultPadding),
                const DecisionLogicPanel(),
                const SizedBox(height: UiConstants.largePadding),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
