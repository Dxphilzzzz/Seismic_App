import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PointMode;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../models/wave.dart';

/// One line of the seismograph.
class TraceChannel {
  final String label;
  final String sub;
  final Float64List Function(Wave) values;

  /// |a| is never negative: draw a solid band -peak..+peak per pixel column.
  final bool mirror;
  const TraceChannel(this.label, this.sub, this.values, {this.mirror = false});
}

/// What is on the screen (times in epoch ms, the node's clock).
class TraceView {
  final Wave wave;
  final double end;
  final double span;
  final List<TraceChannel> channels;
  final Color? color;
  final double? cursor;
  const TraceView({
    required this.wave,
    required this.end,
    required this.span,
    required this.channels,
    this.color,
    this.cursor,
  });
}

const _labelWidth = 66.0;
const _axisHeight = 20.0;

/// The same drawing as the node's dashboard (SIM/web/ui/assets/js/charts/
/// TraceChart.js) and the web app (Seismograph.tsx): each trace is centred and
/// scaled to its own peak, a min/max envelope per pixel column, dashed time
/// lines. Drag sideways = look back, pinch = zoom, tap = time and values,
/// double-tap = live. Up and down still scrolls the page.
class TraceChart extends StatefulWidget {
  final ValueNotifier<TraceView?> view;
  final void Function(double ms) onPan;

  /// [factor] > 1 = show more time; [at] = the time under the fingers.
  final void Function(double factor, double at) onZoom;
  final void Function(double at) onTap;
  final VoidCallback onLive;
  const TraceChart({
    super.key,
    required this.view,
    required this.onPan,
    required this.onZoom,
    required this.onTap,
    required this.onLive,
  });

  @override
  State<TraceChart> createState() => _TraceChartState();
}

class _TraceChartState extends State<TraceChart> {
  double _lastX = 0;
  double _lastScale = 1;
  int _fingers = 0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final plot = math.max(1.0, box.maxWidth - _labelWidth);
        double msPerPixel() => (widget.view.value?.span ?? 0) / plot;
        double timeAt(double x) {
          final v = widget.view.value;
          if (v == null) return 0;
          final part = ((x - _labelWidth) / plot).clamp(0.0, 1.0);
          return v.end - v.span + part * v.span;
        }

        return GestureDetector(
          onTapUp: (d) => widget.onTap(timeAt(d.localPosition.dx)),
          onDoubleTap: widget.onLive,
          child: RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: {
              _PanZoomRecognizer:
                  GestureRecognizerFactoryWithHandlers<_PanZoomRecognizer>(
                    _PanZoomRecognizer.new,
                    (r) => r
                      ..onStart = (d) {
                        _lastX = d.localFocalPoint.dx;
                        _lastScale = 1;
                        _fingers = d.pointerCount;
                      }
                      ..onUpdate = (d) {
                        final x = d.localFocalPoint.dx;
                        if (d.pointerCount != _fingers) {
                          // A finger was added or lifted: the middle jumps.
                          _fingers = d.pointerCount;
                        } else {
                          if (d.pointerCount > 1 && d.scale > 0) {
                            widget.onZoom(_lastScale / d.scale, timeAt(x));
                          }
                          widget.onPan(-(x - _lastX) * msPerPixel());
                        }
                        _lastX = x;
                        _lastScale = d.scale;
                      },
                  ),
            },
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                painter: TracePainter(widget.view),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Two fingers belong to the chart at once, before the page can take them as a
/// scroll. One finger must first move sideways.
class _PanZoomRecognizer extends ScaleGestureRecognizer {
  final _down = <int>{};

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _down.add(event.pointer);
    if (_down.length > 1) resolve(GestureDisposition.accepted);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _down.remove(event.pointer);
    }
    super.handleEvent(event);
  }

  @override
  void rejectGesture(int pointer) {
    _down.remove(pointer);
    super.rejectGesture(pointer);
  }
}

class TracePainter extends CustomPainter {
  final ValueNotifier<TraceView?> view;
  TracePainter(this.view) : super(repaint: view);

  static const _gapMs = 1500.0; // a longer pause breaks the line
  static const _minScale = 0.002; // m/s² (0.2 gal): noise still looks like one
  static const _steps = [1, 2, 5, 10, 15, 30, 60, 120, 300];

  @override
  bool shouldRepaint(TracePainter old) => old.view != view;

  TextPainter _text(
    Canvas canvas,
    String text,
    Offset at, {
    Color color = AppColors.secondaryText,
    double size = 11,
    FontWeight weight = FontWeight.w400,
    bool centered = false,
    bool draw = true,
  }) {
    final p = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: weight,
          fontFamily: 'Roboto',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    if (draw) p.paint(canvas, centered ? at.translate(-p.width / 2, 0) : at);
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final v = view.value;
    if (v == null || v.wave.isEmpty || size.width < 120) return;
    canvas.clipRect(Offset.zero & size);
    final t = v.wave.t;
    final plotW = size.width - _labelWidth;
    final bottom = size.height - _axisHeight;
    final start = v.end - v.span;
    double xOf(double time) => _labelWidth + (time - start) / v.span * plotW;

    // ---- Time lines and labels (the node's clock, in local time) ----
    final step =
        _steps
            .map((s) => s * 1000.0)
            .where((s) => s / v.span * plotW >= 68)
            .firstOrNull ??
        _steps.last * 1000.0;
    final dash = Paint()
      ..color = AppColors.primaryBlue.withValues(alpha: 0.5)
      ..strokeWidth = 1;
    for (var time = (start / step).ceil() * step; time <= v.end; time += step) {
      final x = xOf(time);
      for (var y = 0.0; y < bottom; y += 8) {
        canvas.drawLine(Offset(x, y), Offset(x, y + 4), dash);
      }
      final clock = _clock(time);
      if (x > _labelWidth + 24 && x < size.width - 24) {
        _text(canvas, clock, Offset(x, bottom + 4), centered: true);
      }
    }

    // ---- Traces ----
    final first = lowerBound(t, start - _gapMs);
    final stop = lowerBound(t, v.end + _gapMs);
    final shownFrom = lowerBound(t, start);
    final shownTo = lowerBound(t, v.end + 1);
    final cursor = v.cursor;
    final cursorAt = cursor == null || cursor < start || cursor > v.end
        ? -1
        : _nearest(t, cursor);
    final rowH = bottom / v.channels.length;
    final line = Paint()
      ..color = v.color ?? AppColors.primaryText
      ..strokeWidth = 1;
    final rule = Paint()..color = AppColors.border;

    for (final (row, channel) in v.channels.indexed) {
      final top = row * rowH;
      final mid = top + rowH / 2;
      final values = channel.values(v.wave);
      canvas.drawLine(
        Offset(0, top + rowH),
        Offset(size.width, top + rowH),
        rule,
      );
      var peak = 0.0;
      for (var i = shownFrom; i < shownTo; i++) {
        peak = math.max(peak, values[i].abs());
      }
      final scale = math.max(peak, _minScale);
      final amp = rowH / 2 * 0.9;
      _text(
        canvas,
        channel.label,
        Offset(6, mid - 22),
        color: AppColors.accent,
        size: 12,
        weight: FontWeight.w700,
      );
      _text(canvas, channel.sub, Offset(6, mid - 7));
      final gal = (scale * 100).toStringAsFixed(scale < 0.1 ? 2 : 1);
      _text(canvas, '±$gal gal', Offset(6, mid + 7));

      canvas.save();
      canvas.clipRect(Rect.fromLTWH(_labelWidth, top, plotW, rowH));
      final points = channel.mirror
          ? _band(t, values, first, stop, xOf, mid, amp / scale)
          : _envelope(t, values, first, stop, xOf, mid, amp / scale);
      canvas.drawRawPoints(PointMode.lines, points, line);
      canvas.restore();

      if (cursorAt >= 0) {
        final text = '${(values[cursorAt] * 100).toStringAsFixed(2)} gal';
        _tag(canvas, text, xOf(t[cursorAt]) + 5, top + 3, size.width);
      }
    }

    // ---- Tap cursor: a line and the time of the nearest sample ----
    if (cursorAt >= 0) {
      final x = xOf(t[cursorAt]);
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, bottom),
        Paint()..color = AppColors.secondaryText,
      );
      final tenth = (t[cursorAt] % 1000) ~/ 100;
      final label = '${_clock(t[cursorAt])}.$tenth';
      _tag(canvas, label, x, bottom + 1, size.width, centered: true);
    }
  }

  static String _clock(double ms) =>
      formatTime(DateTime.fromMillisecondsSinceEpoch(ms.floor()));

  static int _nearest(List<double> t, double time) {
    final i = lowerBound(t, time);
    if (i == 0) return 0;
    if (i >= t.length) return t.length - 1;
    return time - t[i - 1] <= t[i] - time ? i - 1 : i;
  }

  /// One vertical stroke per pixel column, -peak .. +peak.
  static Float32List _band(
    List<double> t,
    List<double> values,
    int first,
    int stop,
    double Function(double) xOf,
    double mid,
    double k,
  ) {
    final out = <double>[];
    double? col;
    var peak = 0.0;
    void flush() {
      if (col == null) return;
      final h = math.max(peak * k, 0.5);
      out.addAll([col, mid - h, col, mid + h]);
    }

    for (var i = first; i < stop; i++) {
      final x = xOf(t[i]).floorToDouble() + 0.5;
      if (x != col) {
        flush();
        col = x;
        peak = 0;
      }
      peak = math.max(peak, values[i].abs());
    }
    flush();
    return Float32List.fromList(out);
  }

  /// Per pixel column a stroke from the lowest to the highest value, joined to
  /// the next column unless there is a gap in time.
  static Float32List _envelope(
    List<double> t,
    List<double> values,
    int first,
    int stop,
    double Function(double) xOf,
    double mid,
    double k,
  ) {
    final out = <double>[];
    double yOf(double v) => mid - v * k;
    double? col;
    var lo = 0.0, hi = 0.0, last = 0.0;
    var before = double.negativeInfinity;
    void flush() {
      if (col == null) return;
      // At least one pixel high, or a flat column would not be drawn.
      final (a, b) = (yOf(hi), yOf(lo));
      out.addAll([col, a, col, math.max(b, a + 1)]);
    }

    for (var i = first; i < stop; i++) {
      final v = values[i];
      final x = xOf(t[i]).floorToDouble() + 0.5;
      if (x != col) {
        flush();
        if (col != null && t[i] - before <= _gapMs) {
          out.addAll([col, yOf(last), x, yOf(v)]);
        }
        col = x;
        lo = hi = v;
      } else {
        lo = math.min(lo, v);
        hi = math.max(hi, v);
      }
      last = v;
      before = t[i];
    }
    flush();
    return Float32List.fromList(out);
  }

  /// Small box with a value, kept inside the chart.
  void _tag(
    Canvas canvas,
    String text,
    double x,
    double y,
    double width, {
    bool centered = false,
  }) {
    TextPainter label({bool draw = false, Offset at = Offset.zero}) => _text(
      canvas,
      text,
      at,
      color: Colors.white,
      size: 12,
      weight: FontWeight.w600,
      draw: draw,
    );
    final w = label().width + 10;
    var left = centered ? x - w / 2 : x;
    if (!centered && left + w > width) left = x - 10 - w;
    left = left.clamp(0.0, math.max(0.0, width - w));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, y, w, 18),
        const Radius.circular(4),
      ),
      Paint()..color = AppColors.primaryText,
    );
    label(draw: true, at: Offset(left + 5, y + 2));
  }
}
