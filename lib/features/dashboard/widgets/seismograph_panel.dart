import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/seismic_provider.dart';
import '../../../core/providers/wave_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/intensity.dart';
import '../../../i18n/app_texts.dart';
import '../../../models/wave.dart';
import '../../../shared/widgets/custom_card.dart';
import '../../help/help_sheet.dart';
import 'trace_chart.dart';

enum _Mode {
  all('All 3'),
  z('Z only'),
  combined('Combined');

  final String label;
  const _Mode(this.label);
}

// Channel codes without a station name: HN = accelerometer, Z/N/E = direction.
final _z = TraceChannel('HNZ', 'Z Vertical', (w) => w.z);
final _channels = {
  _Mode.combined: [TraceChannel('Combined', 'X+Y+Z', (w) => w.m, mirror: true)],
  _Mode.all: [
    _z,
    TraceChannel('HNN', 'Y Horizontal', (w) => w.y),
    TraceChannel('HNE', 'X Horizontal', (w) => w.x),
  ],
  _Mode.z: [_z],
};

/// Live Seismograph: the node's real waveform (about 50 samples per second),
/// the same as on its own dashboard and the website.
class SeismographPanel extends StatefulWidget {
  const SeismographPanel({super.key});

  @override
  State<SeismographPanel> createState() => _SeismographPanelState();
}

class _SeismographPanelState extends State<SeismographPanel> {
  static const _options = [1, 2, 5, 10];
  static const _minSpan = 5000.0;
  static const _tick = Duration(milliseconds: 100);

  /// This far behind the newest reading there is no live waveform.
  static const _staleMs = 20000;

  /// The live edge is further behind than this: jump instead of scrolling.
  static const _maxBehind = 6000.0;

  final _view = ValueNotifier<TraceView?>(null);
  final _clock = Stopwatch()..start();
  late final WaveProvider _waves = context.read<WaveProvider>();
  late final AppLifecycleListener _lifecycle;
  Timer? _timer;
  bool _inFront = true;
  int _minutes = 5;
  _Mode _mode = _Mode.all;

  // Follow = the right edge is the newest sample; span null = the time window.
  bool _follow = true;
  double? _span;
  double _end = 0;
  double? _cursor;

  /// Live right edge. Samples come in 2-second pieces; it moves at normal speed
  /// in between, so the wave scrolls instead of jumping.
  double _edge = 0;

  double get _window => _minutes * 60000.0;
  bool get _isLive => _follow && _span == null;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        final inFront = state == AppLifecycleState.resumed;
        if (inFront != _inFront) setState(() => _inFront = inFront);
      },
    );
    _waves.addListener(_refresh);
  }

  @override
  void dispose() {
    _waves.removeListener(_refresh);
    _waves.hide();
    _timer?.cancel();
    _lifecycle.dispose();
    _view.dispose();
    super.dispose();
  }

  void _setVisible(bool visible, DateTime? newest) {
    if (visible && newest != null) {
      _waves.show(Duration(minutes: _minutes), newest);
      _timer ??= Timer.periodic(_tick, (_) => _advance());
    } else if (!visible) {
      _waves.hide();
      _timer?.cancel();
      _timer = null;
    }
  }

  void _advance() {
    final passed = _clock.elapsedMilliseconds.toDouble();
    _clock.reset();
    final wave = _waves.wave;
    if (wave.isEmpty) return;
    final last = wave.t.last;
    final jump = MediaQuery.disableAnimationsOf(context);
    final before = _edge;
    if (jump || _edge > last) {
      _edge = last;
    } else if (last - _edge > _maxBehind) {
      _edge = last - 2000;
    } else {
      _edge = math.min(last, _edge + passed);
    }
    if (_follow && _edge != before) _refresh();
  }

  void _refresh() {
    if (!mounted) return;
    final wave = _waves.wave;
    if (wave.isEmpty) return;
    if (_edge == 0) setState(() => _edge = wave.t.last); // first data
    final span = _span ?? _window;
    final end = _follow ? _edge : _clampEnd(_end, span);
    final tone = context.read<SeismicProvider>().currentPeis;
    _view.value = TraceView(
      wave: wave,
      end: end,
      span: span,
      channels: _channels[_mode]!,
      color: tone == null || tone.tone == PeisTone.weak ? null : tone.color,
      cursor: _cursor,
    );
  }

  /// Not past the newest sample, nor before the oldest one.
  double _clampEnd(double end, double span) {
    final first = _waves.wave.t.first;
    return math.min(_edge, math.max(end, first + span));
  }

  void _change(VoidCallback change) {
    setState(change);
    _refresh();
  }

  void _goLive() => _change(() {
    _follow = true;
    _span = null;
    _cursor = null;
  });

  void _moveTo(double end, double span) => _change(() {
    _span = span >= _window ? null : span;
    _follow = end >= _edge; // back at the right edge: follow live again
    _end = _waves.wave.isEmpty ? end : _clampEnd(end, span);
  });

  double get _currentEnd => _follow ? _edge : _end;

  void _pan(double ms) => _moveTo(_currentEnd + ms, _span ?? _window);

  void _zoom(double factor, double at) {
    final span = _span ?? _window;
    final next = (span * factor).clamp(_minSpan, _window);
    // Keep the time under the fingers in place.
    final part = ((at - (_currentEnd - span)) / span).clamp(0.0, 1.0);
    _moveTo(at + (1 - part) * next, next);
  }

  @override
  Widget build(BuildContext context) {
    final (newest, pga, live) = context
        .select<SeismicProvider, (DateTime?, double?, bool)>(
          (p) => (p.lastReadingAt, p.currentData?.pga, p.isSensorAvailable),
        );
    // Another tab of the app is open: Visibility comes from the IndexedStack.
    _setVisible(_inFront && Visibility.of(context), newest);
    final wave = context.select<WaveProvider, Wave>((w) => w.wave);
    final stale =
        wave.isEmpty ||
        (live && newest!.millisecondsSinceEpoch - wave.t.last > _staleMs);
    final level = peis(pga);

    return CustomCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Expanded(
                child: Text(
                  'Live Seismograph',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
              InfoButton('seismograph'),
            ],
          ),
          const Text(
            'Ground shaking in every direction, live · 0.1–25 Hz filter',
            style: TextStyle(fontSize: 13, color: AppColors.secondaryText),
          ),
          if (level != null && pga != null) ...[
            const SizedBox(height: 10),
            Text.rich(
              TextSpan(
                text: pga.toStringAsFixed(2),
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: level.color,
                ),
                children: [
                  TextSpan(
                    text: ' gal · PEIS ${level.roman}, ${level.name}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _Choice<int>(
                  label: 'Time window',
                  value: _minutes,
                  options: {for (final m in _options) m: '$m min'},
                  onChanged: (m) {
                    _minutes = m;
                    _goLive();
                  },
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _Choice<_Mode>(
                  label: 'Show',
                  value: _mode,
                  options: {for (final m in _Mode.values) m: m.label},
                  onChanged: (m) => _change(() => _mode = m),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            height: 270,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(10),
            ),
            child: stale
                ? const Center(child: Text('Waiting for the waveform…'))
                : Semantics(
                    label: 'Seismograph, ${_isLive ? 'live' : 'paused'}',
                    child: TraceChart(
                      view: _view,
                      onPan: _pan,
                      onZoom: _zoom,
                      onTap: (at) => _change(() => _cursor = at),
                      onLive: _goLive,
                    ),
                  ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: _isLive
                ? OutlinedButton.icon(
                    onPressed: stale
                        ? null
                        : () => _change(() {
                            _follow = false;
                            _end = _edge;
                          }),
                    icon: const Icon(Icons.pause_rounded),
                    label: const Text('Pause'),
                  )
                : FilledButton.icon(
                    onPressed: _goLive,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Back to live'),
                  ),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr('trace.hint'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              height: 1.35,
              color: AppColors.secondaryText,
            ),
          ),
        ],
      ),
    );
  }
}

class _Choice<T> extends StatelessWidget {
  final String label;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;
  const _Choice({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: AppColors.secondaryText),
        ),
        DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: value,
            isExpanded: true,
            borderRadius: BorderRadius.circular(12),
            items: [
              for (final e in options.entries)
                DropdownMenuItem(
                  value: e.key,
                  child: Text(e.value, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => onChanged(v as T),
          ),
        ),
      ],
    );
  }
}
