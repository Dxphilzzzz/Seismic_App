import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/intensity.dart';
import '../../i18n/app_texts.dart';
import '../../shared/widgets/bantay.dart';
import '../alarm/alarm_overlay.dart' show StepList;

/// The small (i) button next to a card title. [term] is a key in texts.json.
class InfoButton extends StatelessWidget {
  final String term;
  final Color color;
  const InfoButton(this.term, {super.key, this.color = AppColors.accent});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: () => showHelp(context, term),
      tooltip: AppTexts.instance.term(term, context.lang).title,
      icon: Icon(Icons.info_outline_rounded, size: 20, color: color),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
    );
  }
}

/// "Help & terms": the same texts as the node's dashboard and the web app.
Future<void> showHelp(BuildContext context, [String term = 'guide']) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    builder: (_) => HelpSheet(term: term),
  );
}

class HelpSheet extends StatefulWidget {
  final String term;
  const HelpSheet({super.key, required this.term});

  @override
  State<HelpSheet> createState() => _HelpSheetState();
}

class _HelpSheetState extends State<HelpSheet> {
  final _scroll = ScrollController();
  late String _key = AppTexts.instance.hasTerm(widget.term)
      ? widget.term
      : 'guide';

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _open(String key) {
    setState(() => _key = key);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final texts = AppTexts.instance;
    final term = texts.term(_key, lang);
    const body = TextStyle(
      fontSize: 16,
      height: 1.45,
      color: AppColors.bodyText,
    );

    return SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Bantay(BantayPose.help, size: 64),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  term.title,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(term.short, style: body.copyWith(fontWeight: FontWeight.w600)),
          for (final line in term.body) ...[
            const SizedBox(height: 8),
            Text(line, style: body),
          ],
          if (term.example != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.accentSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${context.tr('g.example')} ${term.example}',
                style: body,
              ),
            ),
          ],
          if (term.steps.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                const Bantay(BantayPose.cover, size: 88),
                const SizedBox(width: 12),
                Expanded(child: StepList(steps: term.steps)),
              ],
            ),
          ],
          if (term.scale) ...[
            const SizedBox(height: 14),
            _PeisTable(lang: lang),
          ],
          if (term.tech.isNotEmpty)
            ExpansionTile(
              key: ValueKey('tech-$_key'),
              tilePadding: EdgeInsets.zero,
              shape: const Border(),
              title: Text(
                context.tr('g.tech'),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              children: [
                for (final line in term.tech)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      line,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ),
              ],
            ),
          const Divider(height: 28),
          Text(
            context.tr('g.more'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            children: [
              for (final key in texts.order)
                if (key != _key)
                  ActionChip(
                    label: Text(texts.term(key, lang).title),
                    onPressed: () => _open(key),
                  ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PeisTable extends StatelessWidget {
  final Lang lang;
  const _PeisTable({required this.lang});

  // Finer than the dashboard's 3 tones (see g.note).
  static Color _color(int level) => level <= 3
      ? AppColors.normalGreen
      : level == 4
      ? AppColors.warningYellow
      : level <= 6
      ? const Color(0xFFF97316)
      : AppColors.criticalRed;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, felt) in AppTexts.instance.felt(lang).indexed)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            decoration: BoxDecoration(
              color: AppColors.cardMuted,
              border: Border(left: BorderSide(color: _color(i + 1), width: 5)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 44,
                  child: Text(
                    romans[i],
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        peisNames[i],
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        felt,
                        style: const TextStyle(
                          height: 1.35,
                          color: AppColors.bodyText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        Text(
          context.tr('g.note'),
          style: const TextStyle(fontSize: 13, color: AppColors.secondaryText),
        ),
      ],
    );
  }
}
