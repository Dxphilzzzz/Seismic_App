import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

import '../core/firebase/firebase_configuration.dart';
import '../models/node_place.dart';
import '../models/seismic_data.dart';
import 'internet_check.dart' as net;
import 'sensor_service.dart';

/// Live readings (/readings), detected events (/events) and the connection
/// state from Firebase Realtime Database, written by the node's uplink.
class FirebaseSensorService implements SensorService {
  static const eventsLimit = 200;

  final DatabaseReference _readings = FirebaseDatabase.instance.ref(
    FirebaseConfiguration.readingsPath,
  );
  final DatabaseReference _events = FirebaseDatabase.instance.ref('events');
  final DatabaseReference _connection = FirebaseDatabase.instance.ref(
    '.info/connected',
  );
  final DatabaseReference _clockOffset = FirebaseDatabase.instance.ref(
    '.info/serverTimeOffset',
  );
  final _seismicController = StreamController<SeismicData>.broadcast();
  final _eventsController = StreamController<List<SeismicEvent>>.broadcast();
  final _connectionController = StreamController<bool>.broadcast();
  final _offsetController = StreamController<Duration>.broadcast();
  final _locationsController = StreamController<NodeLocations>.broadcast();
  final _errorController = StreamController<Object>.broadcast();

  StreamSubscription<DatabaseEvent>? _readingsSubscription;
  StreamSubscription<DatabaseEvent>? _eventsSubscription;
  StreamSubscription<DatabaseEvent>? _connectionSubscription;
  StreamSubscription<DatabaseEvent>? _offsetSubscription;
  StreamSubscription<DatabaseEvent>? _labelSubscription;
  StreamSubscription<DatabaseEvent>? _locationsSubscription;
  NodeLocations _locations = const NodeLocations();

  @override
  Stream<SeismicData> get seismicStream => _seismicController.stream;
  @override
  Stream<List<SeismicEvent>> get eventsStream => _eventsController.stream;
  @override
  Stream<bool> get connectionStream => _connectionController.stream;
  @override
  Stream<Duration> get clockOffsetStream => _offsetController.stream;
  @override
  Stream<Object> get errorStream => _errorController.stream;
  @override
  Stream<NodeLocations> get locationsStream => _locationsController.stream;
  @override
  Stream<Object?> waveStream(int from) {
    final query = FirebaseDatabase.instance
        .ref('wave')
        .orderByChild('t')
        .startAt(from);
    // The node writes over its oldest records: a slot can come back changed.
    final subscriptions = <StreamSubscription<DatabaseEvent>>[];
    late final StreamController<Object?> out;
    out = StreamController<Object?>(
      onListen: () {
        for (final changes in [query.onChildAdded, query.onChildChanged]) {
          subscriptions.add(
            changes.listen(
              (event) => out.add(event.snapshot.value),
              onError: out.addError,
            ),
          );
        }
      },
      onCancel: () => Future.wait([for (final s in subscriptions) s.cancel()]),
    );
    return out.stream;
  }

  @override
  String get sourceLabel => 'Firebase /${FirebaseConfiguration.readingsPath}';

  @override
  Future<bool> internetWorks() => net.internetWorks();

  @override
  void reconnect() {
    FirebaseDatabase.instance.goOffline();
    FirebaseDatabase.instance.goOnline();
  }

  @override
  void start() {
    if (_readingsSubscription != null) return;
    _connectionSubscription = _connection.onValue.listen(
      (event) => _connectionController.add(event.snapshot.value == true),
      onError: _errorController.add,
    );
    _offsetSubscription = _clockOffset.onValue.listen((event) {
      final ms = event.snapshot.value;
      if (ms is num) {
        _offsetController.add(Duration(milliseconds: ms.round()));
      }
    }, onError: _errorController.add);
    _readingsSubscription = _readings
        .orderByKey()
        .limitToLast(500)
        .onChildAdded
        .listen(_onReading, onError: _errorController.add);
    _eventsSubscription = _events
        .orderByKey()
        .limitToLast(eventsLimit)
        .onValue
        .listen(_onEvents, onError: _errorController.add);
    // Only a label: a failure here must not look like a sensor problem.
    void ignore(Object error) => debugPrint('Location: $error');
    _labelSubscription = FirebaseDatabase.instance
        .ref('nodeLabel')
        .onValue
        .listen(
          (e) => _setLocations(_locations.withNodeLabel(e.snapshot.value)),
          onError: ignore,
        );
    _locationsSubscription = FirebaseDatabase.instance
        .ref('locations')
        .onValue
        .listen(
          (e) => _setLocations(_locations.withLocations(e.snapshot.value)),
          onError: ignore,
        );
  }

  void _setLocations(NodeLocations locations) {
    _locations = locations;
    _locationsController.add(locations);
  }

  void _onReading(DatabaseEvent event) {
    final id = event.snapshot.key;
    if (id == null) return;
    try {
      _seismicController.add(
        SeismicData.fromRealtimeDatabase(id, event.snapshot.value),
      );
    } on FormatException catch (error) {
      _errorController.add(error);
    }
  }

  void _onEvents(DatabaseEvent event) {
    final events = <SeismicEvent>[];
    for (final child in event.snapshot.children) {
      final id = child.key;
      if (id == null) continue;
      try {
        events.add(SeismicEvent.fromRealtimeDatabase(id, child.value));
      } on FormatException catch (error) {
        _errorController.add(error);
      }
    }
    events.sort((a, b) => a.start.compareTo(b.start));
    _eventsController.add(events);
  }

  @override
  void stop() {
    _connectionSubscription?.cancel();
    _offsetSubscription?.cancel();
    _readingsSubscription?.cancel();
    _eventsSubscription?.cancel();
    _labelSubscription?.cancel();
    _locationsSubscription?.cancel();
    _connectionSubscription = null;
    _offsetSubscription = null;
    _readingsSubscription = null;
    _eventsSubscription = null;
    _connectionController.add(false);
  }
}
