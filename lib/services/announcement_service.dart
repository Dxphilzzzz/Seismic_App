import 'package:firebase_database/firebase_database.dart';

import '../models/announcement.dart';

class AnnouncementService {
  DatabaseReference get _announcements =>
      FirebaseDatabase.instance.ref('announcements');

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

  Future<void> save(AnnouncementDraft draft, {Announcement? existing}) async {
    final reference = existing == null
        ? _announcements.push()
        : _announcements.child(existing.id);
    final id = reference.key;
    if (id == null) {
      throw StateError('Could not allocate an announcement ID.');
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    await reference.set({
      'title': draft.title.trim(),
      'message': draft.message.trim(),
      'published': draft.published,
      'createdAt': existing?.createdAt ?? now,
      'updatedAt': now,
    });
  }

  Future<void> delete(String id) => _announcements.child(id).remove();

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
