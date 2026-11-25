import 'dart:async';

import 'package:firebase_database/firebase_database.dart';

import '../core/firebase/firebase_configuration.dart';
import '../models/seismic_data.dart';
import '../models/system_health.dart';
import 'sensor_service.dart';

class FirebaseSensorService implements SensorService {
  static const _sensorTimeout = Duration(seconds: 60);
  static const _availabilityCheckInterval = Duration(seconds: 10);

  final DatabaseReference _readings = FirebaseDatabase.instance.ref(
    FirebaseConfiguration.readingsPath,
  );
  final DatabaseReference _connection = FirebaseDatabase.instance.ref(
    '.info/connected',
  );
  final _seismicController = StreamController<SeismicData>.broadcast();
  final _availabilityController = StreamController<bool>.broadcast();
  final _errorController = StreamController<Object>.broadcast();

  StreamSubscription<DatabaseEvent>? _readingsSubscription;
  StreamSubscription<DatabaseEvent>? _connectionSubscription;
  Timer? _availabilityTimer;
  DateTime? _lastReadingAt;
  bool _isConnected = false;

  @override
  Stream<SeismicData> get seismicStream => _seismicController.stream;
  @override
  Stream<SystemHealth?> get healthStream => const Stream<SystemHealth?>.empty();
  @override
  Stream<bool> get availabilityStream => _availabilityController.stream;
  @override
  Stream<Object> get errorStream => _errorController.stream;
  @override
  bool get supportsSimulation => false;
  @override
  String get sourceLabel => 'Firebase /${FirebaseConfiguration.readingsPath}';

  @override
  void start() {
    if (_readingsSubscription != null) return;

    _connectionSubscription = _connection.onValue.listen(
      (event) {
        _isConnected = event.snapshot.value == true;
        _publishAvailability();
      },
      onError: _reportError,
    );
    _readingsSubscription = _readings
        .orderByKey()
        .limitToLast(500)
        .onChildAdded
        .listen(
          _onReading,
          onError: _reportError,
        );
    _availabilityTimer = Timer.periodic(
      _availabilityCheckInterval,
      (_) => _publishAvailability(),
    );
  }

  void _onReading(DatabaseEvent event) {
    final id = event.snapshot.key;
    if (id == null) {
      _errorController.add(
        const FormatException('Sensor reading has no database ID.'),
      );
      return;
    }

    try {
      final reading = SeismicData.fromRealtimeDatabase(id, event.snapshot.value);
      _seismicController.add(reading);
      if (_lastReadingAt == null ||
          reading.timestamp.isAfter(_lastReadingAt!)) {
        _lastReadingAt = reading.timestamp;
      }
      _publishAvailability();
    } on FormatException catch (error) {
      _errorController.add(error);
    }
  }

  void _reportError(Object error) {
    _errorController.add(error);
  }

  void _publishAvailability() {
    final lastReading = _lastReadingAt;
    final age = lastReading == null
        ? null
        : DateTime.now().difference(lastReading);
    final hasRecentReading =
        age != null && age >= Duration.zero && age <= _sensorTimeout;
    _availabilityController.add(_isConnected && hasRecentReading);
  }

  @override
  void toggleEarthquakeSimulation(bool simulate) {
    if (simulate) {
      throw UnsupportedError('Simulation is unavailable for live sensor data.');
    }
  }

  @override
  void stop() {
    _availabilityTimer?.cancel();
    _connectionSubscription?.cancel();
    _readingsSubscription?.cancel();
    _connectionSubscription = null;
    _readingsSubscription = null;
    _isConnected = false;
    _availabilityController.add(false);
  }
}
