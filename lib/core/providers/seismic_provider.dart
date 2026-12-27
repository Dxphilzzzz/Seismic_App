import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/node_place.dart';
import '../../models/seismic_data.dart';
import '../../services/sensor_service.dart';
import '../utils/intensity.dart';

/// Is the app live, and if not, what is broken? The same answers as the web
/// app (Seismic-web/src/hooks/useLiveStatus.ts).
enum LiveStatus {
  /// Just started, or the connection changed a moment ago.
  connecting,
  live,

  /// This phone has no internet.
  internet,

  /// The internet works, but Firebase does not answer (or refuses).
  service,

  /// Firebase answers, but the node stopped sending readings.
  sensor;

  bool get isProblem => this != connecting && this != live;
}

/// Live state of the node, from Firebase only (no demo or cached data).
///
/// LIVE = connected to Firebase AND the newest reading is at most 60 s old by
/// the server's clock (or up to 60 s ahead of it). Otherwise [status] names
/// the broken part, after a short wait ([isLoading]).
class SeismicProvider with ChangeNotifier {
  static const int maxHistoryLength = 500;
  static const sensorTimeout = Duration(seconds: 60);
  static const startupWait = Duration(seconds: 15);
  static const _checkInterval = Duration(seconds: 5);

  /// Short drops, and a phone that wakes up, are not "offline".
  static const lostWait = Duration(seconds: 10);

  /// After a (re)connection the readings need a moment to arrive.
  static const connectedWait = Duration(seconds: 5);
  static const _retryShown = Duration(seconds: 3);

  final SensorService _sensorService;
  final DateTime Function() _now;
  late final DateTime _startedAt;

  final List<SeismicData> _history = [];
  List<SeismicEvent> _events = [];
  NodeLocations _locations = const NodeLocations();
  bool _isConnected = false;
  bool _eventsLoaded = false;
  String? _sensorError;
  Duration _clockOffset = Duration.zero;
  final List<StreamSubscription<Object?>> _subscriptions = [];
  Timer? _timer;
  LiveStatus _lastStatus = LiveStatus.connecting;

  bool _starting = true;
  bool _settling = false;
  Timer? _startTimer;
  Timer? _settleTimer;
  Timer? _retryTimer;

  /// Answer of the last internet check; null = not known (or not needed).
  bool? _internetWorks;
  bool _checkingInternet = false;
  bool _showPast = false;
  bool _disposed = false;

  SeismicProvider(SensorService sensorService, {DateTime Function()? now})
    : _sensorService = sensorService,
      _now = now ?? DateTime.now {
    _startedAt = _now();
    _subscriptions.addAll([
      _sensorService.seismicStream.listen(_onReading),
      _sensorService.eventsStream.listen((events) {
        _events = events;
        _eventsLoaded = true;
        notifyListeners();
      }),
      _sensorService.locationsStream.listen((locations) {
        _locations = locations;
        notifyListeners();
      }),
      _sensorService.connectionStream.listen((connected) {
        if (connected != _isConnected) {
          _isConnected = connected;
          _settling = true;
          _settleTimer?.cancel();
          _settleTimer = Timer(connected ? connectedWait : lostWait, () {
            _settling = false;
            _changed();
          });
        }
        _changed();
      }),
      _sensorService.clockOffsetStream.listen((offset) {
        _clockOffset = offset;
        _changed();
      }),
      _sensorService.errorStream.listen((error) {
        _sensorError = error.toString();
        _changed();
      }),
    ]);
    // Re-check the age of the newest reading: it goes stale without any event.
    _timer = Timer.periodic(_checkInterval, (_) {
      _checkInternet();
      if (status != _lastStatus) _changed();
    });
    _startTimer = Timer(startupWait, () {
      _starting = false;
      _changed();
    });
    _sensorService.start();
  }

  /// Readings, oldest first (at most [maxHistoryLength]).
  List<SeismicData> get historicalData => _history;

  /// Readings, newest first.
  List<SeismicData> get newestFirst => _history.reversed.toList();
  SeismicData? get currentData => _history.isEmpty ? null : _history.last;

  /// Detected events, oldest first.
  List<SeismicEvent> get events => _events;
  bool get eventsLoaded => _eventsLoaded;
  SeismicEvent? get lastEvent => _events.isEmpty ? null : _events.last;
  SeismicEvent? get strongestEvent =>
      _events.isEmpty ? null : _events.reduce((a, b) => b.pga > a.pga ? b : a);

  /// The node's public name and place.
  NodeLocations get locations => _locations;

  bool get isConnected => _isConnected;
  String? get sensorError => _sensorError;
  String get sensorSource => _sensorService.sourceLabel;

  /// The server's time (phone clock + Firebase's measured offset).
  DateTime get now => _now().add(_clockOffset);

  /// When the app started, on the same (server) clock as [now].
  DateTime get startedAt => _startedAt.add(_clockOffset);

  DateTime? get lastReadingAt => currentData?.timestamp;

  LiveStatus get status {
    final last = lastReadingAt;
    final fresh = last != null && now.difference(last).abs() <= sensorTimeout;
    if (fresh && (_isConnected || _settling)) return LiveStatus.live;

    final refused = last == null && _sensorError != null;
    final waiting = _settling || (last == null && _starting && !refused);
    if (waiting || _internetWorks == null) return LiveStatus.connecting;
    if (!_internetWorks!) return LiveStatus.internet;
    return !_isConnected || refused ? LiveStatus.service : LiveStatus.sensor;
  }

  bool get isSensorAvailable => status == LiveStatus.live;

  /// Not known yet: show "Connecting…", not "offline".
  bool get isLoading => status == LiveStatus.connecting;

  /// "Try again" was tapped a moment ago.
  bool get isRetrying => _retryTimer?.isActive ?? false;

  /// "Try again": connect now instead of waiting for the next automatic try.
  void retry() {
    if (isRetrying) return;
    _retryTimer = Timer(_retryShown, notifyListeners);
    _sensorService.reconnect();
    _checkInternet();
    notifyListeners();
  }

  /// "See past records": show the loaded data while offline, until LIVE again.
  bool get showPast => _showPast;
  bool get hasPast => _history.isNotEmpty || _events.isNotEmpty;
  set showPast(bool value) {
    _showPast = value;
    notifyListeners();
  }

  Future<void> _checkInternet() async {
    if (isSensorAvailable || _checkingInternet) return;
    _checkingInternet = true;
    final works = await _sensorService.internetWorks();
    _checkingInternet = false;
    if (_disposed || isSensorAvailable) return;
    _internetWorks = works;
    _changed();
  }

  void _changed() {
    if (isSensorAvailable) {
      _internetWorks = null;
      _showPast = false;
    } else {
      // First check of an outage at once; later ones follow [_checkInterval].
      if (_internetWorks == null) _checkInternet();
    }
    _lastStatus = status;
    notifyListeners();
  }

  /// Readings carry the PGA (node setting firebase.send_pga_events).
  bool get hasPga => _history.any((r) => r.pga != null);

  /// The sustained PEIS level of the 2 newest readings (see intensity.dart).
  Sustained<SeismicData> get sustainedLevel => sustained<SeismicData>(
    newestFirst.take(2).toList(),
    time: (r) => r.timestamp,
    pga: (r) => r.pga,
  );

  void _onReading(SeismicData data) {
    _sensorError = null;
    _history.removeWhere((reading) => reading.id == data.id);
    _history.add(data);
    _history.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    while (_history.length > maxHistoryLength) {
      _history.removeAt(0);
    }
    _changed();
  }

  /// PEIS of the newest reading, only while LIVE.
  PeisInfo? get currentPeis => isSensorAvailable ? currentData?.peisInfo : null;

  @override
  void dispose() {
    _disposed = true;
    for (final t in [_timer, _startTimer, _settleTimer, _retryTimer]) {
      t?.cancel();
    }
    for (final s in _subscriptions) {
      s.cancel();
    }
    _sensorService.stop();
    super.dispose();
  }
}
