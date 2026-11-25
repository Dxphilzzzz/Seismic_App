import 'dart:async';

import 'package:flutter/foundation.dart';
import '../../models/seismic_data.dart';
import '../../models/system_health.dart';
import '../../services/sensor_service.dart';
import '../../services/storage_service.dart';
import '../../services/notification_service.dart';
import '../../services/audio_service.dart';

class SeismicProvider with ChangeNotifier {
  static const int _maxHistoryLength = 500;

  final SensorService _sensorService;

  List<SeismicData> _historicalData = [];
  SeismicData? _currentData;
  SystemHealth? _currentHealth;
  bool _isSensorAvailable = false;
  String? _sensorError;
  bool _isAlertActive = false;
  String _trendStatus = 'Stable'; // Stable, Rising, Dangerous
  bool _isSimulating = false;
  StreamSubscription<SeismicData>? _seismicSubscription;
  StreamSubscription<SystemHealth?>? _healthSubscription;
  StreamSubscription<bool>? _availabilitySubscription;
  StreamSubscription<Object>? _errorSubscription;

  List<SeismicData> get historicalData => _historicalData;
  SeismicData? get currentData => _currentData;
  SystemHealth? get currentHealth => _currentHealth;
  bool get isSensorAvailable => _isSensorAvailable;
  String? get sensorError => _sensorError;
  bool get isAlertActive => _isAlertActive;
  String get trendStatus => _trendStatus;
  bool get isSimulating => _isSimulating;
  bool get supportsSimulation => _sensorService.supportsSimulation;
  String get sensorSource => _sensorService.sourceLabel;

  SeismicProvider(SensorService sensorService)
    : _sensorService = sensorService {
    _loadHistoricalData();
    _listenToStreams();
    _sensorService.start();
  }

  void _loadHistoricalData() {
    _historicalData = StorageService.getHistoricalData()
        .map(
          (data) => SeismicData(
            id: data.id,
            timestamp: data.timestamp,
            x: data.x,
            y: data.y,
            z: data.z,
            intensity: data.intensity,
            level: classifyIntensity(data.intensity),
          ),
        )
        .toList();
    if (_historicalData.length > _maxHistoryLength) {
      _historicalData = _historicalData.sublist(
        _historicalData.length - _maxHistoryLength,
      );
    }
    _currentData = _historicalData.isEmpty ? null : _historicalData.last;
  }

  void _listenToStreams() {
    _seismicSubscription = _sensorService.seismicStream.listen((data) {
      _currentData = data;
      _sensorError = null;
      _historicalData.removeWhere((reading) => reading.id == data.id);
      _historicalData.add(data);
      _historicalData.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      if (_historicalData.length > _maxHistoryLength) {
        _historicalData.removeAt(0);
      }
      _currentData = _historicalData.last;

      StorageService.saveSeismicData(data); // Background save
      _analyzeTrend();
      _checkThresholds(data);
      notifyListeners();
    });

    _healthSubscription = _sensorService.healthStream.listen((health) {
      _currentHealth = health;
      notifyListeners();
    });

    _availabilitySubscription = _sensorService.availabilityStream.listen((
      available,
    ) {
      _isSensorAvailable = available;
      notifyListeners();
    });

    _errorSubscription = _sensorService.errorStream.listen((error) {
      _sensorError = error.toString();
      notifyListeners();
    });
  }

  void _analyzeTrend() {
    if (_historicalData.length < 5) return;

    int risingCount = 0;
    for (int i = _historicalData.length - 4; i < _historicalData.length; i++) {
      if (_historicalData[i].intensity > _historicalData[i - 1].intensity) {
        risingCount++;
      }
    }

    if (risingCount >= 3 && _currentData!.intensity >= 12) {
      _trendStatus = 'Dangerous';
    } else if (risingCount >= 2 && _currentData!.intensity >= 10.5) {
      _trendStatus = 'Rising';
    } else {
      _trendStatus = 'Stable';
    }
  }

  void _checkThresholds(SeismicData data) {
    if (data.level == AlertLevel.critical ||
        data.level == AlertLevel.high ||
        data.level == AlertLevel.moderate) {
      if (!_isAlertActive) {
        _isAlertActive = true;
        _triggerAlert(data.level);
      }
    } else {
      // Auto-resolve if back below critical, or can rely on manual user dismiss
      if (_isAlertActive && data.level == AlertLevel.normal) {
        _isAlertActive = false;
        AudioService.stopSiren();
      }
    }
  }

  void _triggerAlert(AlertLevel level) {
    String title = 'CRITICAL SEISMIC ALERT';
    String body =
        'Intensity level exceeded safe limits. Take cover immediately!';

    if (level == AlertLevel.moderate) {
      title = 'WARNING';
      body = 'Moderate activity detected.';
    } else if (level == AlertLevel.high) {
      title = 'PRE-ALERT WARNING';
      body = 'High risk predicted. Prepare for potential seismic event.';
    }

    NotificationService.showWarningNotification(title: title, body: body);
    AudioService.playSiren();
  }

  void toggleEarthquakeSimulation(bool simulate) {
    if (!_sensorService.supportsSimulation) return;
    _isSimulating = simulate;
    _sensorService.toggleEarthquakeSimulation(simulate);
    notifyListeners();
  }

  void dismissAlert() {
    _isAlertActive = false;
    AudioService.stopSiren();
    notifyListeners();
  }

  @override
  void dispose() {
    _seismicSubscription?.cancel();
    _healthSubscription?.cancel();
    _availabilitySubscription?.cancel();
    _errorSubscription?.cancel();
    _sensorService.stop();
    super.dispose();
  }
}
