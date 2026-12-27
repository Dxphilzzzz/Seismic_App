import '../models/node_place.dart';
import '../models/seismic_data.dart';

/// Where the readings come from. The app has one real source, Firebase
/// (services/firebase_sensor_service.dart); there is no demo or mock source.
abstract class SensorService {
  Stream<SeismicData> get seismicStream;

  /// The detected events, newest last (the whole list at every change).
  Stream<List<SeismicEvent>> get eventsStream;

  /// Connected to Firebase, as reported by `.info/connected`.
  Stream<bool> get connectionStream;

  /// Server clock minus phone clock. The node's clock is NTP-synced, so ages
  /// are measured with the server's clock: a wrong phone clock must not
  /// silence the alarm.
  Stream<Duration> get clockOffsetStream;
  Stream<Object> get errorStream;

  /// The /wave records (see models/wave.dart) whose first sample is at [from]
  /// (epoch ms) or later, then every new one. Downloads only while listened to.
  Stream<Object?> waveStream(int from);

  /// The node's public name and place (/locations and /nodeLabel).
  Stream<NodeLocations> get locationsStream;
  String get sourceLabel;

  /// Does the phone reach the internet at all (not only this server)?
  Future<bool> internetWorks();

  /// Connect again now, without waiting for the next automatic try.
  void reconnect();

  void start();
  void stop();
}
