import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/seismic_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../models/node_report.dart';
import '../../help/help_sheet.dart';

Color toneColor(Tone tone) => switch (tone) {
  Tone.green => AppColors.normalGreen,
  Tone.yellow => AppColors.warningYellow,
  Tone.red => AppColors.criticalRed,
  Tone.blue => AppColors.primaryBlue,
  Tone.purple => AppColors.accent,
};

/// The node's admin-page data while it loads ([loaded] false), when there is
/// none ([report] null), or the newest report.
class NodeReportState {
  final bool loaded;
  final NodeReport? report;
  const NodeReportState.loading() : loaded = false, report = null;
  const NodeReportState(this.report) : loaded = true;
}

/// "Node Status": the three cards of the node's own admin page.
class NodeStatusPanel extends StatefulWidget {
  final NodeReportState state;
  const NodeStatusPanel(this.state, {super.key});

  @override
  State<NodeStatusPanel> createState() => _NodeStatusPanelState();
}

class _NodeStatusPanelState extends State<NodeStatusPanel> {
  // A report gets old without any event from Firebase.
  late final Timer _timer = Timer.periodic(
    const Duration(seconds: 5),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = context.read<SeismicProvider>().now;
    final report = widget.state.report;
    final cards = report?.cards(now) ?? const <StatusCard>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PanelTitle('Node Status', info: 'nodeStatus'),
        Text(
          report == null
              ? 'Health of the Orange Pi node'
              : 'Sent every 30 s · updated ${formatRelative(report.updated, now)}',
          style: const TextStyle(fontSize: 13, color: AppColors.secondaryText),
        ),
        const SizedBox(height: 10),
        if (cards.isEmpty)
          EmptyCard(
            widget.state.loaded
                ? 'No report from the node yet.'
                : 'Loading node status…',
          ),
        for (final card in cards)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _StatusCardView(card),
          ),
      ],
    );
  }
}

class _StatusCardView extends StatelessWidget {
  final StatusCard card;
  const _StatusCardView(this.card);

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(fontSize: 13, color: AppColors.secondaryText);
    final color = switch (card.health) {
      Health.online => AppColors.normalGreen,
      Health.warning => AppColors.warningYellow,
      Health.unreachable => AppColors.criticalRed,
    };
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: card.health == Health.online
              ? AppColors.border
              : color.withValues(alpha: 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        card.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(card.sub, style: small),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(card.badge, color),
              ],
            ),
            const SizedBox(height: 8),
            Text(card.seen, style: small),
            if (card.metrics.isNotEmpty) ...[
              const SizedBox(height: 10),
              TwoColumns([
                for (final m in card.metrics)
                  ValueTile(m.label, m.value, color: toneColor(m.tone)),
              ]),
            ],
            if (card.note.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(card.note, style: small),
            ],
          ],
        ),
      ),
    );
  }
}

// ---- Shared by the admin pages -------------------------------------------------

class PanelTitle extends StatelessWidget {
  final String title;
  final String? info;
  const PanelTitle(this.title, {super.key, this.info});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(
          child: Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ),
        if (info != null) InfoButton(info!),
      ],
    );
  }
}

class EmptyCard extends StatelessWidget {
  final String text;
  const EmptyCard(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.secondaryText),
        ),
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  final String text;
  final Color color;
  const StatusBadge(this.text, this.color, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class ValueTile extends StatelessWidget {
  final String label;
  final String value;
  final String? sub;
  final Color? color;
  const ValueTile(this.label, this.value, {super.key, this.sub, this.color});

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(fontSize: 12, color: AppColors.secondaryText);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.cardMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: small),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: color ?? AppColors.primaryText,
            ),
          ),
          if (sub != null) Text(sub!, style: small),
        ],
      ),
    );
  }
}

/// Rows of two tiles of equal height; the height follows the text.
class TwoColumns extends StatelessWidget {
  final List<Widget> children;
  const TwoColumns(this.children, {super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < children.length; i += 2)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: children[i]),
                  const SizedBox(width: 8),
                  Expanded(
                    child: i + 1 < children.length
                        ? children[i + 1]
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
