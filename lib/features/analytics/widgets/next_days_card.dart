import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/intensity.dart';
import '../../../core/utils/shaking.dart';
import '../../../i18n/app_texts.dart';
import '../../../shared/widgets/custom_card.dart';
import '../../help/help_sheet.dart';

/// "Expected Shaking: Next 7 Days", as on the node's pages (EstimatorView.js).
/// The model has no date input, and a test on the 2015-2025 list found no date
/// pattern that tells the day, so the range is THE SAME for all 7 days and the
/// card says so. Only the history of the selected date changes. Never give the
/// days different ranges, a chance or a status colour. Not part of the alarm.
class NextDaysCard extends StatefulWidget {
  final ShakingModel model;

  /// For tests.
  final DateTime Function() now;
  const NextDaysCard(this.model, {super.key, this.now = DateTime.now});

  @override
  State<NextDaysCard> createState() => _NextDaysCardState();
}

class _NextDaysCardState extends State<NextDaysCard> {
  static const _strongPurple = Color(0xFF5A47D1);
  static const _border = Color(0xFFD4CCFF);
  static const _text = TextStyle(
    fontSize: 15,
    height: 1.45,
    color: AppColors.bodyText,
  );
  static const _note = TextStyle(
    fontSize: 13,
    height: 1.5,
    color: AppColors.secondaryText,
  );

  late DateTime _today = _manila(widget.now().millisecondsSinceEpoch);
  late final Timer _timer;
  int _offset = 0;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    // A page left open passes midnight.
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      final now = _manila(widget.now().millisecondsSinceEpoch);
      if (DateUtils.isSameDay(now, _today)) return;
      setState(() {
        _today = now;
        _offset = 0;
      });
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  /// Philippine time (no daylight saving time) on every phone.
  static DateTime _manila(int ms) => DateTime.fromMillisecondsSinceEpoch(
    ms,
    isUtc: true,
  ).add(const Duration(hours: 8));

  static String _long(DateTime d) => DateFormat('MMMM d, y').format(d);

  String _tr(String key, [Map<String, Object> values = const {}]) {
    var s = context.tr('next7.$key');
    values.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
    return s;
  }

  static String _peis(int level) => 'PEIS ${romans[level - 1]}';

  String _range(ShakingRange r) =>
      _tr('range', {'low': romans[r.low - 1], 'high': romans[r.high - 1]});

  @override
  Widget build(BuildContext context) {
    final m = widget.model;
    final usual = m.usual.estimate!;
    final strongest = m.strongest;
    final day = _today.add(Duration(days: _offset));
    final date = DateFormat('MMMM d').format(day);
    final same = [
      for (final q in m.past)
        if (_manila(q.time) case final d
            when d.month == day.month && d.day == day.day)
          q,
    ];
    int inTen(double share) => (share * 10).round();

    return CustomCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Expanded(
                child: Text(
                  'Expected Shaking: Next 7 Days',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
              InfoButton('estimator'),
            ],
          ),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${_tr('label', {'years': m.years})} ',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(
                  text: _tr('sub', {'place': '${m.town}, ${m.province}'}),
                ),
              ],
            ),
            style: _note,
          ),
          const SizedBox(height: 14),
          Semantics(
            liveRegion: true,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.cardMuted,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _border),
              ),
              child: Column(
                children: [
                  Text(
                    _tr(_offset == 0 ? 'whenToday' : 'when', {
                      'date': DateFormat('EEEE, MMMM d').format(day),
                    }),
                    textAlign: TextAlign.center,
                    style: _text,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _range(usual),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _tr('feltAt', {
                      'peis': _peis(usual.high),
                      'felt': AppTexts.instance.felt(
                        context.lang,
                      )[usual.high - 1],
                    }),
                    textAlign: TextAlign.center,
                    style: _text,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _tr('strong', {
                      'range': _range(strongest.estimate!),
                      'mag': strongest.magnitude.toStringAsFixed(1),
                      'date': _long(_manila(strongest.time)),
                    }),
                    textAlign: TextAlign.center,
                    style: _text,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [for (var i = 0; i < 7; i++) Expanded(child: _day(i))]),
          const SizedBox(height: 10),
          Text(_tr('same'), style: _note),
          const SizedBox(height: 16),
          Text(
            _tr(same.isEmpty ? 'none' : 'past', {'date': date}),
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: _strongPurple,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            _tr(same.isEmpty ? 'noneNote' : 'pastNote', {'years': m.years}),
            style: _text,
          ),
          for (final q in same) _quake(q),
          const SizedBox(height: 10),
          Text(_tr('data'), style: _note),
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: () => setState(() => _open = !_open),
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            icon: Icon(_open ? Icons.expand_less : Icons.info_outline),
            label: Text(_tr('from')),
          ),
          if (_open) ...[
            Text(
              _tr('origin', {
                'count': m.estimated.length,
                'years': m.years,
                'town': m.town,
              }),
              style: _text,
            ),
            for (final q in m.estimated.take(7)) _quake(q),
            const SizedBox(height: 12),
            Text(
              '${_tr('accuracy', {'n': inTen(m.within1), 'reports': NumberFormat('#,###').format(m.testReports), 'years': m.testYears})} '
              '${_tr('caution', {'n': inTen(m.strongTooLow)})}',
              style: _note,
            ),
            const SizedBox(height: 8),
            Text(_tr('source', {'source': m.source}), style: _note),
          ],
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.accentSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${_tr('ready')} ',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: _tr('official')),
                ],
              ),
              style: _text,
            ),
          ),
        ],
      ),
    );
  }

  Widget _day(int i) {
    final d = _today.add(Duration(days: i));
    final on = i == _offset;
    final small = TextStyle(
      fontSize: 11,
      fontWeight: on ? FontWeight.w700 : FontWeight.w400,
      color: on ? Colors.white : AppColors.bodyText,
    );
    // Seven boxes on a narrow phone: shrink a long word, never break it.
    Widget fit(String s, TextStyle style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(s, maxLines: 1, style: style),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Semantics(
        button: true,
        selected: on,
        label: DateFormat('EEEE, MMMM d').format(d),
        excludeSemantics: true,
        onTap: () => setState(() => _offset = i),
        child: Material(
          color: on ? _strongPurple : AppColors.cardMuted,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: on ? _strongPurple : _border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('day-$i'),
            onTap: () => setState(() => _offset = i),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
              child: Column(
                children: [
                  fit(i == 0 ? _tr('today') : DateFormat('E').format(d), small),
                  fit(
                    '${d.day}',
                    small.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  fit(DateFormat('MMM').format(d), small),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// One past earthquake: magnitude, then date, time, distance, PEIS, report.
  Widget _quake(PastQuake q) {
    final d = _manila(q.time);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.only(left: 5),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.cardMuted,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _border),
        ),
        child: Row(
          children: [
            Container(
              width: 74,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              decoration: BoxDecoration(
                color: _strongPurple,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _tr('mag'),
                      style: const TextStyle(fontSize: 13, color: Colors.white),
                    ),
                  ),
                  Text(
                    q.magnitude.toStringAsFixed(1),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _long(d),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(DateFormat('h:mm a').format(d), style: _text),
                  Text(
                    _tr('where', {
                      'km': q.surfaceKm.round(),
                      'depth': q.depthKm.round(),
                    }),
                    style: _text,
                  ),
                  const SizedBox(height: 4),
                  Text(_tr('estimate'), style: _note),
                  Text(
                    q.estimate == null ? _tr('outside') : _range(q.estimate!),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: _strongPurple,
                    ),
                  ),
                  if (q.report != null)
                    Text(
                      _tr('reported', {'peis': _peis(q.report!)}),
                      style: _text,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
