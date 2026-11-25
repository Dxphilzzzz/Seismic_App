import '../models/seismic_data.dart';
import '../models/system_health.dart';

abstract interface class SensorService {
  Stream<SeismicData> get seismicStream;
  Stream<SystemHealth?> get healthStream;
  Stream<bool> get availabilityStream;
  Stream<Object> get errorStream;
  bool get supportsSimulation;
  String get sourceLabel;

  void start();
  void stop();
  void toggleEarthquakeSimulation(bool simulate);
}
