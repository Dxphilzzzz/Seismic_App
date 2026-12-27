import 'dart:async';

import 'package:seismic_app/models/node_place.dart';
import 'package:seismic_app/models/seismic_data.dart';
import 'package:seismic_app/services/sensor_service.dart';

/// TEST FIXTURE only: the app itself has no made-up data source.
class FakeSensor implements SensorService {
  final readings = StreamController<SeismicData>.broadcast(sync: true);
  final events = StreamController<List<SeismicEvent>>.broadcast(sync: true);
  final connection = StreamController<bool>.broadcast(sync: true);
  final offset = StreamController<Duration>.broadcast(sync: true);
  final errors = StreamController<Object>.broadcast(sync: true);

  final locations = StreamController<NodeLocations>.broadcast(sync: true);

  @override
  Stream<NodeLocations> get locationsStream => locations.stream;
  @override
  Stream<SeismicData> get seismicStream => readings.stream;
  @override
  Stream<List<SeismicEvent>> get eventsStream => events.stream;
  @override
  Stream<bool> get connectionStream => connection.stream;
  @override
  Stream<Duration> get clockOffsetStream => offset.stream;
  @override
  Stream<Object> get errorStream => errors.stream;
  final wave = StreamController<Object?>.broadcast(sync: true);
  final waveStarts = <int>[];
  @override
  Stream<Object?> waveStream(int from) {
    waveStarts.add(from);
    return wave.stream;
  }

  @override
  String get sourceLabel => 'test';
  bool internet = true;
  int reconnects = 0;
  @override
  Future<bool> internetWorks() async => internet;
  @override
  void reconnect() => reconnects++;
  @override
  void start() {}
  @override
  void stop() {}

  void reading(DateTime time, double? pga) => readings.add(
    SeismicData(
      id: '${time.millisecondsSinceEpoch}',
      timestamp: time,
      x: 0.1,
      y: 0.7,
      z: 9.77,
      intensity: 9.79,
      level: AlertLevel.normal,
      pga: pga,
    ),
  );
}

SeismicEvent testEvent(DateTime start, double pga) => SeismicEvent(
  id: '${start.millisecondsSinceEpoch}',
  start: start,
  end: start.add(const Duration(seconds: 6)),
  timestamp: start.add(const Duration(seconds: 2)),
  pga: pga,
  magnitude: 10.1,
  status: 'WEAK',
  x: 0,
  y: 0.8,
  z: 10,
);
