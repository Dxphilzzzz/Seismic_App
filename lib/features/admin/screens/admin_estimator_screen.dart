import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/intensity.dart';
import '../../../core/utils/shaking.dart';
import '../../../i18n/app_texts.dart';
import '../../help/help_sheet.dart';
import '../widgets/node_status_panel.dart';

/// "Expected Shaking Estimator", as on the node's admin page
/// (EstimatorView.js). A "what if" tool: it calculates on the phone, saves
/// nothing and has no connection to the alarm.
class AdminEstimatorScreen extends StatefulWidget {
  final ShakingModel? model;
  const AdminEstimatorScreen({super.key, required this.model});

  @override
  State<AdminEstimatorScreen> createState() => _AdminEstimatorScreenState();
}

class _AdminEstimatorScreenState extends State<AdminEstimatorScreen> {
  final _magnitude = TextEditingController();
  final _depth = TextEditingController();
  final _lat = TextEditingController();
  final _lon = TextEditingController();
  String? _province;
  Town? _town;
  ShakingAnswer? _answer;
  Town? _answerTown;

  @override
  void dispose() {
    for (final c in [_magnitude, _depth, _lat, _lon]) {
      c.dispose();
    }
    super.dispose();
  }

  // An old answer must not stay next to new numbers.
  void _changed([VoidCallback? change]) => setState(() {
    change?.call();
    _answer = null;
  });

  static double? _number(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  void _estimate(ShakingModel model) {
    FocusScope.of(context).unfocus();
    setState(() {
      _answerTown = _town;
      _answer = model.estimate(
        magnitude: _number(_magnitude),
        depth: _number(_depth),
        lat: _number(_lat),
        lon: _number(_lon),
        town: _town,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final model = widget.model;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Expected Shaking'),
        actions: const [InfoButton('estimator')],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: model == null
            ? const [EmptyCard('The model file is not available in this app.')]
            : [
                const Text(
                  'What if an earthquake has this size and place? For planning '
                  'and drills only. It does not say that an earthquake will '
                  'occur.',
                  style: TextStyle(
                    height: 1.45,
                    color: AppColors.secondaryText,
                  ),
                ),
                const SizedBox(height: 14),
                _form(model),
                const SizedBox(height: 14),
                switch (_answer) {
                  ShakingRange a => _result(a, _answerTown!),
                  _ => const EmptyCard(
                    'Type the four numbers and select a town. A PHIVOLCS '
                    'earthquake bulletin gives the numbers.',
                  ),
                },
                const SizedBox(height: 14),
                _notes(model),
              ],
      ),
    );
  }

  Widget _field(TextEditingController controller, String label, String hint) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(
        decimal: true,
        signed: true,
      ),
      textInputAction: TextInputAction.next,
      onChanged: (_) => _changed(),
      decoration: InputDecoration(
        labelText: label,
        helperText: hint,
        helperMaxLines: 2,
      ),
    );
  }

  Widget _form(ShakingModel model) {
    final provinces = {for (final t in model.towns) t.province};
    final m = model.magnitude, d = model.depthKm;
    Widget pair(Widget a, Widget b) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: a),
        const SizedBox(width: 12),
        Expanded(child: b),
      ],
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PanelTitle('The earthquake'),
            const SizedBox(height: 12),
            pair(
              _field(
                _magnitude,
                'Magnitude',
                '${m.min.toStringAsFixed(1)} to ${m.max.toStringAsFixed(1)}',
              ),
              _field(
                _depth,
                'Depth (km)',
                '${d.min.round()} to ${d.max.round()} km',
              ),
            ),
            const SizedBox(height: 12),
            pair(
              _field(_lat, 'Latitude (°N)', 'Place of the earthquake'),
              _field(_lon, 'Longitude (°E)', 'Place of the earthquake'),
            ),
            const SizedBox(height: 18),
            const PanelTitle('The town'),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _province,
              decoration: const InputDecoration(labelText: 'Province'),
              items: [
                for (final p in provinces)
                  DropdownMenuItem(value: p, child: Text(p)),
              ],
              onChanged: (p) => _changed(() {
                _province = p;
                _town = null;
              }),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<Town>(
              key: ValueKey(_province), // a new province clears the town
              isExpanded: true,
              initialValue: _town,
              decoration: const InputDecoration(labelText: 'Town'),
              disabledHint: const Text('Select a province first'),
              items: _province == null
                  ? null
                  : [
                      for (final t in model.towns)
                        if (t.province == _province)
                          DropdownMenuItem(value: t, child: Text(t.name)),
                    ],
              onChanged: (t) => _changed(() => _town = t),
            ),
            if (_answer case ShakingError(:final message)) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(
                  message,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => _estimate(model),
              icon: const Icon(Icons.calculate_outlined),
              label: const Text('Estimate shaking'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _result(ShakingRange a, Town town) {
    String peis(int level) => romans[level - 1];
    const text = TextStyle(
      fontSize: 15,
      height: 1.45,
      color: AppColors.bodyText,
    );
    return Semantics(
      liveRegion: true,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const StatusBadge('WHAT IF · ESTIMATE', AppColors.accent),
              const SizedBox(height: 8),
              Text(
                'PEIS ${peis(a.low)} to ${peis(a.high)}',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${town.name}, ${town.province} · ${a.surfaceKm.round()} km '
                'from the epicenter',
                style: text,
              ),
              const SizedBox(height: 8),
              Text(
                'Middle value: PEIS ${peis(a.middle)} '
                '(${peisNames[a.middle - 1]})',
                style: text,
              ),
              const SizedBox(height: 8),
              Text(
                'At PEIS ${peis(a.high)}: '
                '${AppTexts.instance.felt(Lang.en)[a.high - 1]}',
                style: text,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _notes(ShakingModel m) {
    int inTen(double share) => (share * 10).round();
    final reports = m.testReports.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+$)'),
      (_) => ',',
    );
    return Text(
      'The range was correct for about ${inTen(m.within1)} in 10 of $reports '
      'test reports (${m.testYears}). The model often puts strong shaking too '
      'low: the middle value was too low for about ${inTen(m.strongTooLow)} in '
      '10 reports of PEIS V or more. Prepare for the top of the range. Do not '
      'use this to tell people that they are safe.\n\n'
      'Trained with: ${m.source}',
      style: const TextStyle(
        fontSize: 13,
        height: 1.5,
        color: AppColors.secondaryText,
      ),
    );
  }
}
