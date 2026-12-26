import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/providers/seismic_provider.dart';
import '../../core/utils/format.dart';
import '../../core/utils/intensity.dart';
import '../../i18n/app_texts.dart';
import '../../services/alarm_sound.dart';
import '../../services/notification_service.dart';
import '../../shared/widgets/bantay.dart';
import 'alarm_controller.dart';

/// Puts the alarm and the "Shaking felt" notice above every page of the app
/// (MaterialApp.builder), also above open windows such as Help.
class AlarmOverlay extends StatefulWidget {
  final Widget child;
  const AlarmOverlay({super.key, required this.child});

  @override
  State<AlarmOverlay> createState() => _AlarmOverlayState();
}

class _AlarmOverlayState extends State<AlarmOverlay> {
  final _sound = AlarmSound();
  late final AlarmController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AlarmController(
      context.read<SeismicProvider>(),
      onAlarm: _start,
      onClose: _stop,
    );
  }

  void _start(AlarmInfo info, {required bool rising}) {
    if (!rising) _sound.play();
    HapticFeedback.vibrate();
    final lang = context.read<LangController>();
    NotificationService.showAlarm(
      title: '${lang.t('alert.kicker')} · ${info.peis.label}',
      body: 'DROP, COVER and HOLD ON. ${lang.t('alert.away')}',
    );
  }

  void _stop() {
    _sound.stop();
    NotificationService.cancelAlarm();
  }

  @override
  void dispose() {
    _controller.dispose();
    _sound.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      child: widget.child,
      builder: (context, child) {
        final alarm = _controller.alarm;
        final notice = _controller.notice;
        return Stack(
          children: [
            ExcludeSemantics(excluding: alarm != null, child: child),
            if (notice != null)
              _Notice(info: notice, onClose: _controller.dismissNotice),
            if (alarm != null)
              Positioned.fill(
                child: AlarmScreen(info: alarm, onDismiss: _controller.dismiss),
              ),
          ],
        );
      },
    );
  }
}

class _Notice extends StatelessWidget {
  final AlarmInfo info;
  final VoidCallback onClose;
  const _Notice({required this.info, required this.onClose});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF14532D);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Material(
          color: const Color(0xFFE9F9EE),
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: info.peis.color),
          ),
          child: Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${context.tr('notice.felt')} · ${info.peis.label} '
                    '(${info.peis.name}) · ${info.pga.toStringAsFixed(1)} gal · '
                    '${formatTime(info.timestamp)}',
                    style: const TextStyle(color: ink, fontSize: 14),
                  ),
                ),
                IconButton(
                  onPressed: onClose,
                  icon: const Icon(
                    Icons.close,
                    color: ink,
                    semanticLabel: 'Close',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-screen alarm: amber with dark text for PEIS IV–V, red with white text
/// for VI+. It pulses slowly (well under 3 flashes per second), and not at all
/// when the phone asks for reduced motion.
class AlarmScreen extends StatefulWidget {
  final AlarmInfo info;
  final VoidCallback onDismiss;
  const AlarmScreen({super.key, required this.info, required this.onDismiss});

  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final peis = widget.info.peis;
    final strong = peis.tone == PeisTone.strong;
    final ink = strong ? Colors.white : const Color(0xFF2B1B00);
    final from = strong ? const Color(0xFFDC2626) : const Color(0xFFFBBF24);
    final to = strong ? const Color(0xFFB91C1C) : const Color(0xFFF59E0B);
    final lang = context.lang;
    final felt = AppTexts.instance.felt(lang);

    TextStyle style(double size, FontWeight weight) =>
        TextStyle(color: ink, fontSize: size, fontWeight: weight, height: 1.2);

    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      liveRegion: true,
      explicitChildNodes: true,
      label: context.tr('alert.kicker'),
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) =>
            Material(color: Color.lerp(from, to, _pulse.value), child: child),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.warning_amber_rounded,
                                size: 38,
                                color: ink,
                              ),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Text(
                                  context.tr('alert.kicker'),
                                  textAlign: TextAlign.center,
                                  style: style(24, FontWeight.w900),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          FittedBox(
                            child: Text(
                              peis.label,
                              style: style(68, FontWeight.w900),
                            ),
                          ),
                          Text(
                            peis.name,
                            textAlign: TextAlign.center,
                            style: style(22, FontWeight.w800),
                          ),
                          if (felt.length >= peis.level) ...[
                            const SizedBox(height: 4),
                            Text(
                              felt[peis.level - 1],
                              textAlign: TextAlign.center,
                              style: style(16, FontWeight.w600),
                            ),
                          ],
                          const SizedBox(height: 16),
                          const _Steps(),
                          const SizedBox(height: 12),
                          Text(
                            'Peak PGA ${widget.info.pga.toStringAsFixed(1)} gal'
                            ' · ${formatTime(widget.info.timestamp)}',
                            style: style(14, FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: widget.onDismiss,
                    style: FilledButton.styleFrom(
                      backgroundColor: ink,
                      foregroundColor: strong ? to : from,
                      minimumSize: const Size.fromHeight(60),
                      textStyle: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: Text(context.tr('alert.dismiss')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps();

  @override
  Widget build(BuildContext context) {
    final steps = AppTexts.instance.term('alarm', context.lang).steps;
    const text = TextStyle(color: Color(0xFF1F2937), fontSize: 15.5);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'DROP, COVER and HOLD ON',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFFB91C1C),
              fontSize: 21,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Bantay(BantayPose.cover, size: 88),
              const SizedBox(width: 12),
              Expanded(child: StepList(steps: steps)),
            ],
          ),
          const Divider(height: 24),
          Text(
            context.tr('alert.away'),
            style: text.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(context.tr('alert.after'), style: text),
        ],
      ),
    );
  }
}

/// The numbered DROP / COVER / HOLD ON steps (alarm and Help).
class StepList extends StatelessWidget {
  final List<List<String>> steps;
  const StepList({super.key, required this.steps});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final (i, step) in steps.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: const Color(0xFF2B2D42),
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${step.first}\n',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        TextSpan(text: step.skip(1).join(' ')),
                      ],
                    ),
                    style: const TextStyle(
                      color: Color(0xFF1F2937),
                      fontSize: 14.5,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
