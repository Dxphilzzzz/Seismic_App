import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import '../models/node_place.dart';
import '../models/node_report.dart';
import 'location_changes.dart';

/// One line of /activityLogs (announcements and location changes, by any admin
/// on the website or in this app).
class Activity {
  final String message;
  final String actor;
  final DateTime time;
  const Activity(this.message, this.actor, this.time);
}

/// The admin pages that copy the node's own admin page.
class NodeAdminService {
  DatabaseReference get _root => FirebaseDatabase.instance.ref();

  /// Null = no report in Firebase.
  Stream<NodeReport?> watchReport() => _root
      .child('nodeAdmin')
      .onValue
      .map((event) => NodeReport.tryParse(event.snapshot.value));

  /// Newest first.
  Stream<List<Activity>> watchActivities() => _root
      .child('activityLogs')
      .orderByChild('timestamp')
      .limitToLast(50)
      .onValue
      .map((event) => readActivities(event.snapshot.value));

  static List<Activity> readActivities(Object? value) => [
    if (value is Map)
      for (final a in value.values)
        if (a is Map && a['message'] is String && a['timestamp'] is num)
          Activity(
            a['message'] as String,
            '${a['actor'] ?? ''}',
            DateTime.fromMillisecondsSinceEpoch(
              (a['timestamp'] as num).round(),
            ),
          ),
  ]..sort((a, b) => b.time.compareTo(a.time));

  Future<void> selectLocation(NodePlace? place) =>
      _root.update(_changes().select(place));

  Future<void> addLocation(String name, String place, {required bool show}) =>
      _root.update(
        _changes().add(
          NodePlace(
            id: _root.child('locations/saved').push().key!,
            name: name,
            place: place,
          ),
          show: show,
        ),
      );

  Future<void> removeLocation(NodePlace place, {required bool isCurrent}) =>
      _root.update(_changes().remove(place, isCurrent: isCurrent));

  LocationChanges _changes() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in as an administrator first.');
    return LocationChanges(
      activityId: _root.child('activityLogs').push().key!,
      actorEmail: user.email ?? '',
      now: ServerValue.timestamp,
    );
  }
}
