import 'dart:convert';

import '../core/utils/format.dart';

/// What the node's own admin page shows, sent to Firebase /nodeAdmin (admins
/// only, SIM/uplink/report.py). The web twin is Seismic-web/src/types/node.ts
/// + NodeStatusPanel.tsx; the reference is the node's NodeStatusView.js.
class NodeReport {
  /// The node reports every 30 s: three missed reports = unreachable.
  static const timeout = Duration(seconds: 100);

  final DateTime updated;
  final Map<String, dynamic>? status;
  final Map<String, dynamic>? specs;
  final Map<String, dynamic>? summary;

  const NodeReport({
    required this.updated,
    this.status,
    this.specs,
    this.summary,
  });

  /// The value of /nodeAdmin: `{nodeId: record}`. One node for now: the first
  /// one. Null when there is no report.
  static NodeReport? tryParse(Object? value) {
    if (value is! Map || value.isEmpty) return null;
    final node = value.values.first;
    if (node is! Map || node['updated'] is! num) return null;
    return NodeReport(
      updated: DateTime.fromMillisecondsSinceEpoch(
        (node['updated'] as num).round(),
      ),
      status: _json(node['status']),
      specs: _json(node['specs']),
      summary: _json(node['summary']),
    );
  }

  static Map<String, dynamic>? _json(Object? text) {
    if (text is! String) return null;
    try {
      final value = jsonDecode(text);
      return value is Map<String, dynamic> ? value : null;
    } on FormatException {
      return null;
    }
  }

  /// No report for a while: the node is off, or its cable or internet is out.
  bool silent(DateTime now) => now.difference(updated) > timeout;

  /// The state of one requirement: pass, unmet, gap, pending, review, unknown.
  /// A live gap is a fault now (unmet), another gap is a known limitation. When
  /// the node does not answer, nobody knows the live ones: never show PASS.
  String requirementState(Map<String, dynamic> q, DateTime now) {
    final live = q['live'] == true;
    if (live && silent(now)) return 'unknown';
    if (live && q['status'] == 'gap') return 'unmet';
    return '${q['status']}';
  }

  List<StatusCard> cards(DateTime now) {
    final s = status;
    if (s == null) return const [];
    if (silent(now)) {
      return [
        StatusCard(
          name: '${_map(s['node'])['name'] ?? 'Orange Pi node'}',
          sub: '${_map(s['node'])['id'] ?? ''}',
          health: Health.unreachable,
          badge: 'UNREACHABLE',
          seen: 'Last report: ${formatRelative(updated, now)}',
          note: 'The node is off, or it has no internet.',
        ),
      ];
    }
    return [_sensor(s), _node(s), _network(s)];
  }

  static StatusCard _sensor(Map<String, dynamic> s) {
    final acq = s['acquisition'] is Map ? _map(s['acquisition']) : null;
    final last = _map(s['sensor'])['last_reading'];
    final overruns = _num(acq?['overruns']) ?? 0;
    final dropped = _num(acq?['dropped']) ?? 0;
    final ok =
        _map(s['sensor'])['online'] == true &&
        acq != null &&
        acq['stale'] != true &&
        acq['sensor_ok'] != false;
    final warn = ok && (overruns > 0 || dropped > 0);
    return StatusCard(
      name: 'ADXL355 sensor',
      sub: acq == null
          ? 'acquisition service not running'
          : '±${acq['range_g']} g · ${_fixed(acq['odr_hz'], 0)} Hz ODR',
      health: !ok
          ? Health.unreachable
          : warn
          ? Health.warning
          : Health.online,
      badge: !ok
          ? 'NO DATA'
          : warn
          ? 'CHECK'
          : 'ONLINE',
      seen: last is num
          ? 'Last reading: ${formatTime(DateTime.fromMillisecondsSinceEpoch(last.round()))}'
          : 'No readings stored yet',
      metrics: [
        Metric('Sample rate', _fixed(acq?['rate_hz'], 0, ' Hz'), Tone.blue),
        Metric('Chip temp', _fixed(acq?['temp_c'], 1, ' °C'), Tone.yellow),
        Metric(
          'FIFO overruns',
          acq == null ? '-' : '$overruns',
          overruns > 0 ? Tone.red : Tone.green,
        ),
        Metric(
          'Dropped sets',
          acq == null ? '-' : '$dropped',
          dropped > 0 ? Tone.red : Tone.green,
        ),
      ],
      note: acq == null
          ? ''
          : acq['error'] != null
          ? 'Error: ${acq['error']}'
          : 'Trigger STA/LTA ${_fixed(acq['sta_lta'], 1)}'
                '${acq['triggered'] == true ? ' (TRIGGERED)' : ''} · '
                '${acq['events_saved'] ?? 0} events saved, '
                '${acq['triggers_rejected'] ?? 0} rejected since start',
    );
  }

  static StatusCard _node(Map<String, dynamic> s) {
    final node = _map(s['node']);
    final sys = _map(s['system']);
    final disk = _map(s['storage']);
    final total = _num(sys['mem_total']);
    final free = _num(sys['mem_available']);
    final diskFree = _num(disk['disk_free']);
    final diskTotal = _num(disk['disk_total']);
    final hot = (_num(sys['cpu_temp_c']) ?? 0) >= 75;
    final low =
        diskFree != null &&
        diskTotal != null &&
        diskTotal > 0 &&
        diskFree / diskTotal < 0.1;
    return StatusCard(
      name: '${node['name'] ?? 'Orange Pi node'}',
      sub: '${node['hostname'] ?? 'orangepi'} · ${node['id'] ?? ''}',
      health: hot || low ? Health.warning : Health.online,
      badge: hot
          ? 'HOT'
          : low
          ? 'DISK LOW'
          : 'ONLINE',
      seen:
          'Up ${_uptime(_num(sys['uptime_s']))} · load ${_fixed(sys['load_1m'], 2)}',
      metrics: [
        Metric(
          'CPU temp',
          _fixed(sys['cpu_temp_c'], 1, ' °C'),
          hot ? Tone.red : Tone.yellow,
        ),
        Metric(
          'Memory used',
          total == null || free == null || total == 0
              ? '-'
              : '${((total - free) / total * 100).round()}% of ${_bytes(total)}',
          Tone.purple,
        ),
        Metric('SD card free', _bytes(diskFree), low ? Tone.red : Tone.green),
        Metric('Database', _bytes(_num(disk['db_bytes'])), Tone.blue),
      ],
      note:
          'Readings waiting to be sent: ${_map(s['uplink'])['pending'] ?? '-'}',
    );
  }

  static StatusCard _network(Map<String, dynamic> s) {
    final net = s['network'] is Map ? _map(s['network']) : null;
    final time = _map(s['time']);
    final wan = _map(net?['interfaces']).values
        .whereType<Map<String, dynamic>>()
        .where((i) => i['role'] == 'wan')
        .firstOrNull;
    final ips = wan?['ipv4'];
    final portal =
        net != null && net['stale'] != true && net['portal_running'] == true;
    final synced = time['synced'] == true;
    final (gps, gpsTone, gpsOffset) = _gps(s['gps']);
    return StatusCard(
      name: 'Access point & time',
      sub: net?['lan'] == null
          ? 'No access point detected'
          : 'Portal on ${net!['lan']}',
      health: portal && synced ? Health.online : Health.warning,
      badge: !synced
          ? 'CLOCK'
          : portal
          ? 'PORTAL ON'
          : 'NO PORTAL',
      seen: synced
          ? 'Clock synced (NTP) · ${time['timezone'] ?? ''}'
          : 'Clock NOT synced: timestamps may be wrong',
      metrics: [
        Metric(
          'Portal clients',
          net == null ? '-' : '${net['clients'] ?? 0}',
          Tone.blue,
        ),
        Metric(
          'Portal',
          portal ? 'Running' : 'Off',
          portal ? Tone.green : Tone.red,
        ),
        Metric(
          'Internet (WAN)',
          wan == null
              ? 'none'
              : ips is List && ips.isNotEmpty
              ? '${ips.first}'.split('/').first
              : 'no address',
          wan == null ? Tone.yellow : Tone.green,
        ),
        Metric(
          'Time sync',
          synced ? 'Synced' : 'Not synced',
          synced ? Tone.green : Tone.red,
        ),
        Metric('GPS', gps, gpsTone),
        Metric('GPS vs clock', gpsOffset, Tone.blue),
      ],
      note: net?['wan_dashboard'] == true
          ? 'Local dashboard also open on the router network (testing)'
          : 'Local dashboard only on the access point',
    );
  }

  static (String, Tone, String) _gps(Object? value) {
    if (value is! Map) return ('Not installed', Tone.yellow, '-');
    if (value['stale'] == true) return ('Service stopped', Tone.red, '-');
    final ms = value['nmea_offset_ms'];
    final offset = ms is num ? '${ms > 0 ? '+' : ''}$ms ms (rough)' : '-';
    return switch (value['status']) {
      'fix' => (
        'Fix ${'${value['fix']}'.toUpperCase()} · ${value['sats_used'] ?? '?'} sats',
        Tone.green,
        offset,
      ),
      'no_fix' => (
        'No fix · ${value['sats_in_view'] ?? 0} in view',
        Tone.yellow,
        offset,
      ),
      'no_data' => ('No module / no data', Tone.yellow, '-'),
      'disabled' => ('Disabled', Tone.yellow, '-'),
      _ => ('No serial port', Tone.yellow, '-'),
    };
  }

  // ---- Specifications --------------------------------------------------------

  List<Map<String, dynamic>> get headline => _list(specs?['headline']);
  List<Map<String, dynamic>> get requirements => _list(specs?['requirements']);
  List<Map<String, dynamic>> get specGroups => _list(specs?['groups']);

  // ---- Period comparison -----------------------------------------------------

  /// Rows for `day`, `month` or `year`, newest first.
  List<Map<String, dynamic>> periods(String period) =>
      _list(summary?[period]).reversed.toList();

  /// "2026-12-27" → "Dec 27, 2026", "2026-12" → "Dec 2026".
  static String periodLabel(Object? key) {
    final parts = '$key'.split('-');
    final month = parts.length > 1 ? int.tryParse(parts[1]) : null;
    if (month == null || month < 1 || month > 12) return parts.first;
    final name = monthNames[month - 1];
    return parts.length > 2
        ? '$name ${int.tryParse(parts[2]) ?? parts[2]}, ${parts[0]}'
        : '$name ${parts[0]}';
  }
}

enum Health { online, warning, unreachable }

enum Tone { green, yellow, red, blue, purple }

class Metric {
  final String label;
  final String value;
  final Tone tone;
  const Metric(this.label, this.value, this.tone);
}

class StatusCard {
  final String name;
  final String sub;
  final Health health;
  final String badge;
  final String seen;
  final List<Metric> metrics;
  final String note;
  const StatusCard({
    required this.name,
    required this.sub,
    required this.health,
    required this.badge,
    required this.seen,
    required this.note,
    this.metrics = const [],
  });
}

Map<String, dynamic> _map(Object? v) =>
    v is Map<String, dynamic> ? v : const {};
List<Map<String, dynamic>> _list(Object? v) => [
  if (v is List)
    for (final item in v)
      if (item is Map<String, dynamic>) item,
];
num? _num(Object? v) => v is num ? v : null;
String _fixed(Object? v, int digits, [String unit = '']) =>
    v is num ? '${v.toStringAsFixed(digits)}$unit' : '-';

/// A number of the period table, or "-".
String formatFixed(Object? v, int digits) => _fixed(v, digits);

String _bytes(num? n) {
  const mb = 1024 * 1024;
  if (n == null) return '-';
  return n >= 1024 * mb
      ? '${(n / 1024 / mb).toStringAsFixed(1)} GB'
      : '${(n / mb).round()} MB';
}

String _uptime(num? seconds) {
  if (seconds == null) return '-';
  final d = Duration(seconds: seconds.round());
  if (d.inDays > 0) return '${d.inDays}d ${d.inHours % 24}h';
  if (d.inHours > 0) return '${d.inHours}h ${d.inMinutes % 60}m';
  return '${d.inMinutes}m';
}
