import 'dart:async';
import 'dart:math';
import 'package:uuid/uuid.dart';
import '../models/seismic_data.dart';
import '../models/system_health.dart';

class MockSensorService {
  final _uuid = const Uuid();
  final _random = Random();

  Timer? _timer;
  bool _isEarthquakeSimulated = false;

  final _seismicController = StreamController<SeismicData>.broadcast();
  final _healthController = StreamController<SystemHealth>.broadcast();

  Stream<SeismicData> get seismicStream => _seismicController.stream;
  Stream<SystemHealth> get healthStream => _healthController.stream;

  void startMocking() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 1500), (timer) {
      _generateData();
    });
  }

  void stopMocking() {
    _timer?.cancel();
  }

  void toggleEarthquakeSimulation(bool simulate) {
    _isEarthquakeSimulated = simulate;
  }

  void _generateData() {
    double baseIntensity;
    if (_isEarthquakeSimulated) {
      baseIntensity = 12.5 + _random.nextDouble() * 5.5;
    } else {
      if (_random.nextDouble() < 0.05) {
        baseIntensity = 10.5 + _random.nextDouble() * 2.0;
      } else {
        baseIntensity = 0.1 + _random.nextDouble() * 1.0;
      }
    }

    double x =
        (baseIntensity / 3) * (_random.nextBool() ? 1 : -1) +
        (_random.nextDouble() * 0.2);
    double y =
        (baseIntensity / 3) * (_random.nextBool() ? 1 : -1) +
        (_random.nextDouble() * 0.2);
    double z =
        (baseIntensity / 3) * (_random.nextBool() ? 1 : -1) +
        (_random.nextDouble() * 0.2);

    final data = SeismicData(
      id: _uuid.v4(),
      timestamp: DateTime.now(),
      x: x,
      y: y,
      z: z,
      intensity: baseIntensity,
      level: classifyIntensity(baseIntensity),
    );

    _seismicController.add(data);

    final health = SystemHealth(
      batteryPercentage: 85.0 + (_random.nextDouble() * 2 - 1),
      isCharging: true,
      solarInputPower: 15.0 + _random.nextDouble() * 5.0,
    );
    _healthController.add(health);
  }
}
