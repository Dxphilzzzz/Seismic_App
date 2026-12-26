import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// The live waveform in Firebase (/wave): the node's 0.1–25 Hz X/Y/Z at about
/// 50 samples per second, one record per 2 seconds, last 10 minutes only.
/// Written by SIM/uplink/wave.py; format in FIREBASE_CONTRACT.md. The web twin
/// is Seismic-web/src/lib/wave.ts.
///
/// Times are epoch ms (the node's clock), values m/s². [m] = √(x² + y² + z²).
class Wave {
  final Float64List t, x, y, z, m;
  const Wave._(this.t, this.x, this.y, this.z, this.m);
  Wave._empty(int n)
    : this._(
        Float64List(n),
        Float64List(n),
        Float64List(n),
        Float64List(n),
        Float64List(n),
      );

  static const keep = Duration(minutes: 10);
  static const _unit = 1e-5;

  int get length => t.length;
  bool get isEmpty => t.isEmpty;

  /// One /wave record: t = first sample, d = ms to the last one, k = multiplier,
  /// v = base64 int16 little-endian (all x, all y, all z). Null if unreadable.
  static Wave? tryParse(Object? value) {
    if (value is! Map) return null;
    final (t0, d, k, v) = (value['t'], value['d'], value['k'], value['v']);
    if (t0 is! num || d is! num || k is! num || v is! String) return null;
    if (t0 <= 0 || d < 0 || k <= 0) return null;
    final Uint8List raw;
    try {
      raw = base64Decode(v);
    } on FormatException {
      return null;
    }
    final n = raw.length ~/ 6;
    if (n < 2 || raw.length != n * 6) return null;
    final data = ByteData.sublistView(raw);
    double at(int i) => data.getInt16(2 * i, Endian.little) * k * _unit;
    final out = Wave._empty(n);
    for (var i = 0; i < n; i++) {
      final (x, y, z) = (at(i), at(n + i), at(2 * n + i));
      out.t[i] = t0 + d * i / (n - 1);
      out.x[i] = x;
      out.y[i] = y;
      out.z[i] = z;
      out.m[i] = math.sqrt(x * x + y * y + z * z);
    }
    return out;
  }

  /// Records (oldest first) as one wave.
  static Wave join(List<Wave> records) {
    final out = Wave._empty(records.fold(0, (sum, r) => sum + r.length));
    var at = 0;
    for (final r in records) {
      out.t.setAll(at, r.t);
      out.x.setAll(at, r.x);
      out.y.setAll(at, r.y);
      out.z.setAll(at, r.z);
      out.m.setAll(at, r.m);
      at += r.length;
    }
    return out;
  }
}

/// First index i with t[i] >= time (t ascending).
int lowerBound(List<double> t, double time) {
  var lo = 0, hi = t.length;
  while (lo < hi) {
    final mid = (lo + hi) >> 1;
    if (t[mid] < time) {
      lo = mid + 1;
    } else {
      hi = mid;
    }
  }
  return lo;
}
