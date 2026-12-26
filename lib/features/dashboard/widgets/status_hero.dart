import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/seismic_provider.dart';
import '../../../core/utils/intensity.dart';
import '../../../i18n/app_texts.dart';
import '../../../shared/widgets/bantay.dart';
import '../../help/help_sheet.dart';

enum _Mood { nopga, calm, light, alert, danger }

/// "Right now": the plain-words summary. The advice follows the SUSTAINED level
/// (the alarm's rule), so one knock never shows "Drop, cover"; the level at the
/// bottom is the newest reading. No Bantay in a warning.
class StatusHero extends StatelessWidget {
  const StatusHero({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SeismicProvider>();
    final level = provider.sustainedLevel.level;
    final mood = !provider.hasPga
        ? _Mood.nopga
        : level >= 6
        ? _Mood.danger
        : level >= alertLevel
        ? _Mood.alert
        : level >= noticeLevel
        ? _Mood.light
        : _Mood.calm;
    final (background, edge, ink) = switch (mood) {
      _Mood.nopga => (
        const Color(0xFFF1F5F9),
        const Color(0xFFCBD5E1),
        const Color(0xFF2B2D42),
      ),
      _Mood.calm => (
        const Color(0xFFE9F9EE),
        const Color(0xFF8FDFAB),
        const Color(0xFF2B2D42),
      ),
      _Mood.light => (
        const Color(0xFFF3FBE9),
        const Color(0xFFF59E0B),
        const Color(0xFF2B2D42),
      ),
      _Mood.alert => (
        const Color(0xFFFBBF24),
        const Color(0xFFB45309),
        const Color(0xFF2B1B00),
      ),
      _Mood.danger => (
        const Color(0xFFDC2626),
        const Color(0xFF991B1B),
        Colors.white,
      ),
    };
    final warning = mood == _Mood.alert || mood == _Mood.danger;
    final now = provider.currentPeis;
    final pga = provider.currentData?.pga;

    return Semantics(
      liveRegion: warning,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: edge, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('hero.kicker').toUpperCase(),
                    style: TextStyle(
                      color: ink,
                      fontSize: 13,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                InfoButton('alarm', color: ink),
              ],
            ),
            Row(
              children: [
                if (warning)
                  Icon(Icons.warning_amber_rounded, size: 64, color: ink)
                else
                  Bantay(switch (mood) {
                    _Mood.calm => BantayPose.calm,
                    _Mood.light => BantayPose.light,
                    _ => BantayPose.wait,
                  }, size: 84),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('hero.${mood.name}.title'),
                        style: TextStyle(
                          color: ink,
                          fontSize: 22,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        context.tr('hero.${mood.name}.text'),
                        style: TextStyle(
                          color: ink,
                          fontSize: 15.5,
                          height: 1.35,
                          fontWeight: warning
                              ? FontWeight.w700
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Divider(height: 24, color: ink.withValues(alpha: 0.2)),
            Wrap(
              spacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  now?.label ?? '—',
                  style: TextStyle(
                    color: ink,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  now == null || pga == null
                      ? context.tr('hero.noReading')
                      : '${now.name} · ${pga.toStringAsFixed(2)} gal',
                  style: TextStyle(color: ink, fontSize: 14),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
