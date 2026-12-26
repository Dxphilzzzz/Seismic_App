import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../i18n/app_texts.dart';

class LanguageMenu extends StatelessWidget {
  const LanguageMenu({super.key});

  @override
  Widget build(BuildContext context) {
    final current = context.lang;
    return PopupMenuButton<Lang>(
      tooltip: context.tr('lang'),
      initialValue: current,
      onSelected: context.read<LangController>().set,
      itemBuilder: (_) => [
        for (final lang in Lang.values)
          PopupMenuItem(value: lang, child: Text(langNames[lang]!)),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.translate_rounded, size: 18),
            const SizedBox(width: 4),
            Text(
              langNames[current]!,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
