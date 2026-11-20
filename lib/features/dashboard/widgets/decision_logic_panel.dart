import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/custom_card.dart';
import '../../../../core/providers/seismic_provider.dart';

class DecisionLogicPanel extends StatelessWidget {
  const DecisionLogicPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SeismicProvider>(
      builder: (context, provider, child) {
        final data = provider.currentData;
        final trend = provider.trendStatus;
        final isAlert = provider.isAlertActive;

        final intensityStr = data?.intensity.toStringAsFixed(2) ?? '0.00';
        final isInputMet = data != null && data.intensity >= 10.5;

        final isPatternMet = (data?.intensity ?? 0) >= 10.5;
        final patternColor = isPatternMet
            ? AppColors.warningYellow
            : AppColors.normalGreen;

        final isTrendMet = trend != 'Stable';
        final trendColor = trend == 'Dangerous'
            ? AppColors.criticalRed
            : (trend == 'Rising'
                  ? AppColors.preAlertOrange
                  : AppColors.normalGreen);

        return CustomCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.account_tree_outlined,
                    color: AppColors.primaryText,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Decision Logic',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _LogicStep(
                icon: Icons.sensors,
                title: 'Input Signals',
                description: 'Magnitude: $intensityStr m/s² (Weak < 10.5)',
                statusColor: isInputMet
                    ? AppColors.warningYellow
                    : AppColors.normalGreen,
                isMet: isInputMet,
              ),
              const _LogicConnector(),
              _LogicStep(
                icon: Icons.analytics_outlined,
                title: 'Pattern Analysis',
                description: isPatternMet
                    ? 'Magnitude is above 10.5 m/s²'
                    : 'Magnitude is within the weak range',
                statusColor: patternColor,
                isMet: isPatternMet,
              ),
              const _LogicConnector(),
              _LogicStep(
                icon: Icons.query_stats,
                title: 'Trend Detection',
                description: trend,
                statusColor: trendColor,
                isMet: isTrendMet,
              ),
              if (isAlert) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.criticalRed.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppColors.criticalRed.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.warning, color: AppColors.criticalRed),
                      const SizedBox(width: 8),
                      Text(
                        'RESULT: SIREN ACTIVATED',
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: AppColors.criticalRed,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _LogicStep extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final Color statusColor;
  final bool isMet;

  const _LogicStep({
    required this.icon,
    required this.title,
    required this.description,
    required this.statusColor,
    required this.isMet,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.secondaryText.withValues(alpha: 0.3),
            ),
          ),
          child: Icon(icon, size: 20, color: AppColors.secondaryText),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 4),
              Text(
                description,
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        if (isMet) Icon(Icons.check_circle, color: statusColor, size: 20),
      ],
    );
  }
}

class _LogicConnector extends StatelessWidget {
  const _LogicConnector();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 17, top: 4, bottom: 4),
      child: Container(
        width: 2,
        height: 16,
        color: AppColors.secondaryText.withValues(alpha: 0.3),
      ),
    );
  }
}
