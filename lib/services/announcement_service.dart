import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/announcement.dart';

class AnnouncementService {
  DatabaseReference get _root => FirebaseDatabase.instance.ref();

  DatabaseReference get _announcements => _root.child('announcements');

  DatabaseReference get _announcementLogs => _root.child('announcementLogs');

  Stream<List<Announcement>> watchPublicAnnouncements() {
    return _announcements
        .orderByChild('published')
        .equalTo(true)
        .onValue
        .map((event) => _readAnnouncements(event.snapshot, newestFirst: true));
  }

  Stream<List<Announcement>> watchAllAnnouncements() {
    return _announcements
        .orderByChild('updatedAt')
        .onValue
        .map((event) => _readAnnouncements(event.snapshot, newestFirst: true));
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

  Future<void> save(AnnouncementDraft draft, {Announcement? existing}) async {
    final id = existing?.id ?? _announcements.push().key;
    if (id == null) {
      throw StateError('Could not allocate an announcement ID.');
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError(
        'An administrator must be signed in to save announcements.',
      );
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final title = draft.title.trim();
    final action = existing == null
        ? (draft.published ? 'published' : 'created')
        : existing.published != draft.published
        ? (draft.published ? 'published' : 'unpublished')
        : 'updated';
    final logId = _announcementLogs.push().key;
    if (logId == null) {
      throw StateError('Could not allocate an announcement log ID.');
    }

    await _root.update({
      'announcements/$id': {
        'title': title,
        'message': draft.message.trim(),
        'published': draft.published,
        'createdAt': existing?.createdAt ?? now,
        'updatedAt': now,
      },
      'announcementLogs/$logId': _logData(
        announcementId: id,
        title: title,
        action: action,
        user: user,
        timestamp: now,
      ),
    });
  }

  Future<void> delete(Announcement announcement) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError(
        'An administrator must be signed in to delete announcements.',
      );
    }

    final logId = _announcementLogs.push().key;
    if (logId == null) {
      throw StateError('Could not allocate an announcement log ID.');
    }
    final now = DateTime.now().millisecondsSinceEpoch;

    await _root.update({
      'announcements/${announcement.id}': null,
      'announcementLogs/$logId': _logData(
        announcementId: announcement.id,
        title: announcement.title,
        action: 'deleted',
        user: user,
        timestamp: now,
      ),
    });
  }

  Map<String, Object> _logData({
    required String announcementId,
    required String title,
    required String action,
    required User user,
    required int timestamp,
  }) => {
    'announcementId': announcementId,
    'title': title,
    'action': action,
    'actorUid': user.uid,
    'actorEmail': user.email ?? '',
    'timestamp': timestamp,
  };

  List<Announcement> _readAnnouncements(
    DataSnapshot snapshot, {
    required bool newestFirst,
  }) {
    final announcements =
        snapshot.children
            .where((child) => child.key != null)
            .map((child) => Announcement.fromData(child.key!, child.value))
            .toList()
          ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt));

    return newestFirst ? announcements.reversed.toList() : announcements;
  }
}
