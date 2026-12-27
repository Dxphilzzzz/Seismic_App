import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/seismic_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../help/help_sheet.dart';
import '../widgets/node_status_panel.dart';

/// "Specifications & Requirements", as on the node's admin page (SpecsView.js).
class AdminSpecsScreen extends StatelessWidget {
  final ValueListenable<NodeReportState> report;
  const AdminSpecsScreen({super.key, required this.report});

  static const _status = {
    'pass': ('PASS', AppColors.normalGreen),
    'gap': ('GAP', AppColors.criticalRed),
    'pending': ('PENDING', AppColors.warningYellow),
    'review': ('REVIEW', AppColors.primaryBlue),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Specifications'),
        actions: const [InfoButton('specs')],
      ),
      body: ValueListenableBuilder(
        valueListenable: report,
        builder: (context, state, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: _content(context, state),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, NodeReportState state) {
    const muted = TextStyle(fontSize: 13, color: AppColors.secondaryText);
    final r = state.report;
    if (r == null || r.requirements.isEmpty) {
      return [
        EmptyCard(
          state.loaded
              ? 'The node does not send its specifications yet.'
              : 'Loading specifications…',
        ),
      ];
    }
    int count(String s) => r.requirements.where((q) => q['status'] == s).length;
    final measured = r.specsMeasured;
    return [
      Text(
        'The 11 expert requirements, measured on this node, plus key specs'
        '${measured == null ? '' : ' · measured ${formatRelative(measured, context.read<SeismicProvider>().now)}'}',
        style: muted,
      ),
      const SizedBox(height: 12),
      TwoColumns([
        for (final t in r.headline)
          ValueTile('${t['label']}', '${t['value']}', sub: '${t['sub']}'),
      ]),
      const SizedBox(height: 16),
      Text(
        '${count('pass')} of ${r.requirements.length} met · '
        '${count('gap')} known gap(s) · ${count('pending')} pending · '
        '${count('review')} for expert review',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      for (final q in r.requirements) _requirement(q),
      for (final g in r.specGroups) ...[
        const SizedBox(height: 12),
        PanelTitle('${g['title']}'),
        const SizedBox(height: 6),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                for (final item in (g['items'] as List? ?? const []))
                  if (item is Map)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text('${item['label']}', style: muted),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 3,
                            child: Text(
                              '${item['value']}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ),
      ],
    ];
  }

  Widget _requirement(Map<String, dynamic> q) {
    const muted = TextStyle(fontSize: 13, color: AppColors.secondaryText);
    final (label, color) = _status[q['status']] ?? _status['review']!;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: color, width: 5)),
        ),
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${q['no']}. ${q['name']}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text('Required: ${q['required']}', style: muted),
                  Text(
                    'This node: ${q['value']}',
                    style: const TextStyle(fontSize: 13),
                  ),
                  if ('${q['note'] ?? ''}'.isNotEmpty)
                    Text(
                      '${q['note']}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                        color: AppColors.secondaryText,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            StatusBadge(label, color),
          ],
        ),
      ),
    );
  }
}
