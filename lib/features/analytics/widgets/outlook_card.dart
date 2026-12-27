import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/shaking.dart';
import '../../../i18n/app_texts.dart';
import '../../../shared/widgets/custom_card.dart';
import '../../help/help_sheet.dart';

/// "Seismic Activity Outlook", as on the node's public page (OutlookView.js):
/// a past pattern in calm words, never a prediction. No status colours here.
class OutlookCard extends StatelessWidget {
  final Outlook outlook;
  const OutlookCard(this.outlook, {super.key});

  @override
  Widget build(BuildContext context) {
    const text = TextStyle(
      fontSize: 15,
      height: 1.5,
      color: AppColors.bodyText,
    );
    final count = context
        .tr('outlook.count')
        .replaceAll('{from}', outlook.from)
        .replaceAll('{to}', outlook.to)
        .replaceAll('{n}', '${outlook.inTen}')
        .replaceAll('{mag}', '${outlook.magnitude}');
    return CustomCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Expanded(
                child: Text(
                  'Seismic Activity Outlook',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
              InfoButton('outlook'),
            ],
          ),
          Text(
            context.tr('outlook.sub'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          Text(count, style: text.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          ExcludeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Row(
                children: [
                  for (var i = 0; i < 10; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: i < outlook.inTen
                                  ? AppColors.accent
                                  : AppColors.cardMuted,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: i < outlook.inTen
                                    ? AppColors.accent
                                    : const Color(0xFFD4CCFF),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr('outlook.key'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          Text(context.tr('outlook.felt'), style: text),
          const SizedBox(height: 10),
          Text(context.tr('outlook.pattern'), style: text),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${context.tr('outlook.ready')} ',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: context.tr('outlook.do')),
              ],
            ),
            style: text,
          ),
        ],
      ),
    );
  }
}
