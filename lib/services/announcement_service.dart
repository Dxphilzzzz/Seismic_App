import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/announcement.dart';
import 'announcement_changes.dart';

class AnnouncementService {
  DatabaseReference get _root => FirebaseDatabase.instance.ref();

  DatabaseReference get _announcements => _root.child('announcements');

  DatabaseReference get _announcementLogs => _root.child('announcementLogs');

  Stream<List<Announcement>> watchPublicAnnouncements() {
    return _announcements
        .orderByChild('createdAt')
        .limitToLast(50)
        .onValue
        .map(
          (event) => [
            for (final a in readAll(event.snapshot.value))
              if (a.published) a,
          ],
        );
  }

  Stream<List<Announcement>> watchAllAnnouncements() {
    return _announcements
        .orderByChild('createdAt')
        .onValue
        .map((event) => readAll(event.snapshot.value));
  }

  Stream<List<AnnouncementLog>> watchAnnouncementLogs({
    String? announcementId,
  }) {
    final query = announcementId == null
        ? _announcementLogs.orderByChild('timestamp').limitToLast(200)
        : _announcementLogs
              .orderByChild('announcementId')
              .equalTo(announcementId);

    return query.onValue.map((event) {
      final logs =
          event.snapshot.children
              .where((child) => child.key != null)
              .map((child) => AnnouncementLog.fromData(child.key!, child.value))
              .toList()
            ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
      return logs.reversed.toList();
    });
  }

  Future<void> save(AnnouncementDraft draft, {Announcement? existing}) =>
      _root.update(_changes(existing?.id).save(draft, existing));

  Future<void> delete(Announcement announcement) =>
      _root.update(_changes(announcement.id).delete(announcement.title));

  AnnouncementChanges _changes(String? id) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError(
        'An administrator must be signed in to change announcements.',
      );
    }
    return AnnouncementChanges(
      id: id ?? _announcements.push().key!,
      logId: _announcementLogs.push().key!,
      activityId: _root.child('activityLogs').push().key!,
      actorUid: user.uid,
      actorEmail: user.email ?? '',
      now: ServerValue.timestamp,
    );
  }

  /// Newest change first. A record that cannot be read is left out: it must
  /// not hide the others.
  static List<Announcement> readAll(Object? value) {
    final announcements = <Announcement>[];
    if (value is Map) {
      value.forEach((id, data) {
        try {
          announcements.add(Announcement.fromData('$id', data));
        } on FormatException {
          // Not an announcement.
        }
      });
    }
    return announcements..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }
}
