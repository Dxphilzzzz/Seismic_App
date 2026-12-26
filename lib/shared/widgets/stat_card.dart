import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../features/help/help_sheet.dart';

class Stat {
  final String label;
  final String value;
  final String sub;
  final IconData icon;
  final Color color;
  final String? info;
  const Stat(
    this.label,
    this.value,
    this.sub,
    this.icon,
    this.color, {
    this.info,
  });
}

/// Cards of equal height per row: 2 columns on phones, more on tablets. The
/// height follows the text, so large system fonts are not cut off.
class StatGrid extends StatelessWidget {
  final List<Stat> stats;
  final int wideColumns;
  const StatGrid({super.key, required this.stats, this.wideColumns = 3});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 600 ? wideColumns : 2;
        return Column(
          children: [
            for (var i = 0; i < stats.length; i += columns)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var c = 0; c < columns; c++) ...[
                        if (c > 0) const SizedBox(width: 10),
                        Expanded(
                          child: i + c < stats.length
                              ? _StatCard(stats[i + c])
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final Stat stat;
  const _StatCard(this.stat);

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 40,
              child: Row(
                children: [
                  Icon(stat.icon, size: 22, color: stat.color),
                  const Spacer(),
                  if (stat.info != null) InfoButton(stat.info!),
                ],
              ),
            ),
            Text(
              stat.label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.secondaryText,
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                stat.value,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              stat.sub,
              style: const TextStyle(
                fontSize: 13,
                height: 1.3,
                color: AppColors.secondaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
