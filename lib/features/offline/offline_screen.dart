import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/providers/seismic_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../i18n/app_texts.dart';
import '../../shared/widgets/bantay.dart';

/// Shows [builder] only while the node sends data. Otherwise a page says what
/// is broken (or "Connecting…" for a moment). "See past records" shows
/// [builder] again with a bar that says the data is old.
class LiveOnly extends StatelessWidget {
  final WidgetBuilder builder;

  /// Shown under the offline message, e.g. the announcements.
  final Widget? footer;
  const LiveOnly({super.key, required this.builder, this.footer});

  @override
  Widget build(BuildContext context) {
    final (status, past) = context.select<SeismicProvider, (LiveStatus, bool)>(
      (p) => (p.status, p.showPast),
    );
    if (status == LiveStatus.live) return builder(context);
    if (past) {
      return Column(
        children: [
          const _PastBar(),
          Expanded(child: builder(context)),
        ],
      );
    }
    if (status == LiveStatus.connecting) {
      return BantayMessage(
        title: context.tr('hero.loading.title'),
        lines: [context.tr('hero.loading.text')],
        busy: true,
      );
    }
    return OfflineView(status, footer: footer);
  }
}

String _lastReading(BuildContext context, SeismicProvider provider) {
  final last = provider.lastReadingAt;
  return last == null
      ? context.tr('offline.never')
      : '${context.tr('offline.last')}: ${formatDateTime(last)}';
}

/// What is broken, in plain words; that the app cannot warn now; and what to
/// do. Goes away by itself when readings come back.
class OfflineView extends StatelessWidget {
  final LiveStatus problem;
  final Widget? footer;
  const OfflineView(this.problem, {super.key, this.footer});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SeismicProvider>();
    return BantayMessage(
      title: context.tr('offline.${problem.name}.title'),
      lines: [context.tr('offline.${problem.name}.text')],
      note: _lastReading(context, provider),
      footer: footer,
      children: [
        _Parts(problem),
        const SizedBox(height: 16),
        const _SafetyNote(),
        if (problem == LiveStatus.internet) ...[
          const SizedBox(height: 16),
          Text(
            context.tr('offline.local'),
            textAlign: TextAlign.center,
            style: const TextStyle(height: 1.4, color: AppColors.bodyText),
          ),
          const SelectableText(
            'http://10.0.0.1',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.accent,
            ),
          ),
        ],
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: provider.isRetrying ? null : provider.retry,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(
              context.tr(
                provider.isRetrying ? 'offline.checking' : 'offline.again',
              ),
            ),
          ),
        ),
        if (provider.hasPast) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => provider.showPast = true,
              icon: const Icon(Icons.history_rounded),
              label: Text(context.tr('offline.past')),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          context.tr('offline.retry'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.secondaryText),
        ),
      ],
    );
  }
}

/// Your device → server → sensor. Behind the broken part nothing is known.
class _Parts extends StatelessWidget {
  final LiveStatus problem;
  const _Parts(this.problem);

  @override
  Widget build(BuildContext context) {
    final broken = switch (problem) {
      LiveStatus.internet => 0,
      LiveStatus.service => 1,
      _ => 2,
    };
    Widget part(int i, IconData icon, String name) {
      final (state, mark, color) = i < broken
          ? ('ok', Icons.check_rounded, const Color(0xFF15803D))
          : i == broken
          ? ('bad', Icons.close_rounded, const Color(0xFFB91C1C))
          : ('unknown', Icons.help_outline_rounded, AppColors.secondaryText);
      return Expanded(
        child: MergeSemantics(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              border: Border.all(color: color.withValues(alpha: 0.45)),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Icon(icon, size: 24, color: AppColors.primaryText),
                const SizedBox(height: 4),
                Text(
                  context.tr('offline.part.$name'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Icon(mark, size: 18, color: color),
                Text(
                  context.tr('offline.state.$state'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          part(0, Icons.smartphone_rounded, 'device'),
          part(1, Icons.cloud_outlined, 'server'),
          part(2, Icons.sensors_rounded, 'sensor'),
        ],
      ),
    );
  }
}

class _SafetyNote extends StatelessWidget {
  const _SafetyNote();

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      color: const Color(0xFFFEF3C7),
      border: Border.all(color: AppColors.warningYellow),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(
      context.tr('offline.safety'),
      textAlign: TextAlign.center,
      style: const TextStyle(
        height: 1.35,
        fontWeight: FontWeight.w700,
        color: Color(0xFF3B2600),
      ),
    ),
  );
}

/// Above the past records: they are old, and the app is not live.
class _PastBar extends StatelessWidget {
  const _PastBar();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SeismicProvider>();
    final status = provider.status;
    const ink = Color(0xFF7F1D1D);
    return Container(
      width: double.infinity,
      color: const Color(0xFFFEF2F2),
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    status.isProblem
                        ? 'offline.${status.name}.title'
                        : 'hero.loading.title',
                  ),
                  style: const TextStyle(
                    color: ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${context.tr('offline.old')} '
                  '${_lastReading(context, provider)}',
                  style: const TextStyle(color: ink, fontSize: 13),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => provider.showPast = false,
            child: Text(context.tr('offline.back')),
          ),
        ],
      ),
    );
  }
}

/// A build without Firebase settings.
class SetupScreen extends StatelessWidget {
  const SetupScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: BantayMessage(
        title: context.tr('setup.title'),
        lines: [context.tr('setup.text')],
      ),
    ),
  );
}

class BantayMessage extends StatelessWidget {
  final String title;
  final List<String> lines;
  final String? note;
  final bool busy;

  /// More widgets under the text, above the note.
  final List<Widget> children;
  final Widget? footer;
  const BantayMessage({
    super.key,
    required this.title,
    required this.lines,
    this.note,
    this.busy = false,
    this.children = const [],
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Bantay(BantayPose.wait, size: 130),
            const SizedBox(height: 20),
            Semantics(
              liveRegion: true,
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            for (final line in lines) ...[
              const SizedBox(height: 10),
              Text(
                line,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.4,
                  color: AppColors.bodyText,
                ),
              ),
            ],
            if (busy) ...[
              const SizedBox(height: 20),
              const CircularProgressIndicator(),
            ],
            if (children.isNotEmpty) ...[
              const SizedBox(height: 20),
              ...children,
            ],
            if (note != null) ...[
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.accentSoft,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  note!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
            if (footer != null) ...[const SizedBox(height: 28), footer!],
          ],
        ),
      ),
    );
  }
}
