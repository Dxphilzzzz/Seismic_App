import '../core/utils/intensity.dart';

/// The old app rule on total acceleration (incl. gravity): 10.5 / 12 m/s².
/// The web app and the node use the same values; see FIREBASE_CONTRACT.md.
enum AlertLevel { normal, moderate, high, critical }

AlertLevel classifyIntensity(double intensity) {
  if (intensity >= 12) return AlertLevel.critical;
  if (intensity >= 10.5) return AlertLevel.moderate;
  return AlertLevel.normal;
}

double? _optionalNumber(Object? value) =>
    value is num && value.isFinite ? value.toDouble() : null;

DateTime _time(num value) {
  final v = value.toInt();
  return DateTime.fromMillisecondsSinceEpoch(v < 10000000000 ? v * 1000 : v);
}

Map<String, Object?> _object(Object? value, String what) {
  if (value is! Map) throw FormatException('$what is not an object.');
  final data = <String, Object?>{};
  value.forEach((key, v) {
    if (key is String) data[key] = v;
  });
  return data;
}

/// One Firebase /readings record: the peak of a 2-s window from the node.
class SeismicData {
  final String id;
  final DateTime timestamp;
  final double x;
  final double y;
  final double z;

  /// `magnitude` in Firebase: total acceleration incl. gravity (m/s²), NOT an
  /// earthquake magnitude.
  final double intensity;
  final AlertLevel level;

  /// Band-limited PGA (gal, gravity removed); null in older records.
  final double? pga;

  SeismicData({
    required this.id,
    required this.timestamp,
    required this.x,
    required this.y,
    required this.z,
    required this.intensity,
    required this.level,
    this.pga,
  });

  PeisInfo? get peisInfo => peis(pga);

  factory SeismicData.fromRealtimeDatabase(String id, Object? value) {
    final data = _object(value, 'Sensor reading');
    final magnitude = data['magnitude'];
    final x = data['x'];
    final y = data['y'];
    final z = data['z'];
    final status = data['status'];
    final timestamp = data['timestamp'];
    const statuses = {'WEAK', 'MODERATE', 'STRONG'};

    if (magnitude is! num ||
        x is! num ||
        y is! num ||
        z is! num ||
        status is! String ||
        !statuses.contains(status) ||
        timestamp is! num) {
      throw const FormatException('Sensor reading data is incomplete.');
    }
    final intensity = magnitude.toDouble();
    return SeismicData(
      id: id,
      timestamp: _time(timestamp),
      x: x.toDouble(),
      y: y.toDouble(),
      z: z.toDouble(),
      intensity: intensity,
      level: classifyIntensity(intensity),
      pga: _optionalNumber(data['pga']),
    );
  }
}

/// One Firebase /events record: an earthquake that the node detected
/// (STA/LTA trigger confirmed by ≥ 3 s of sustained shaking).
class SeismicEvent {
  final String id;
  final DateTime start;
  final DateTime end;

  /// The strongest second.
  final DateTime timestamp;
  final double pga;
  final double magnitude;
  final String status;
  final double x;
  final double y;
  final double z;

  SeismicEvent({
    required this.id,
    required this.start,
    required this.end,
    required this.timestamp,
    required this.pga,
    required this.magnitude,
    required this.status,
    required this.x,
    required this.y,
    required this.z,
  });

  PeisInfo get peisInfo => peis(pga)!;
  Duration get duration => end.difference(start);

  factory SeismicEvent.fromRealtimeDatabase(String id, Object? value) {
    final d = _object(value, 'Event');
    final nums = [
      'start',
      'end',
      'timestamp',
      'pga',
      'magnitude',
      'x',
      'y',
      'z',
    ];
    if (nums.any((k) => d[k] is! num) || d['status'] is! String) {
      throw const FormatException('Event data is incomplete.');
    }
    double n(String k) => (d[k] as num).toDouble();
    return SeismicEvent(
      id: id,
      start: _time(d['start'] as num),
      end: _time(d['end'] as num),
      timestamp: _time(d['timestamp'] as num),
      pga: n('pga'),
      magnitude: n('magnitude'),
      status: d['status'] as String,
      x: n('x'),
      y: n('y'),
      z: n('z'),
    );
  }
}
