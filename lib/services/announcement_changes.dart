import '../models/announcement.dart';

/// The announcement format shared with the web app (2026-12-26, see
/// FIREBASE_CONTRACT.md), as one atomic multi-path update. The web twin is
/// Seismic-web/src/lib/announcements.ts: keep the two in step.
///
/// `published` (mobile) and `active` (web) both mean "visible to the public".
/// Every write sets both, so app versions from before this date also work.
class AnnouncementChanges {
  final String id;
  final String logId;
  final String activityId;
  final String actorUid;
  final String actorEmail;

  /// Firebase's server timestamp: the rules refuse times ahead of the server.
  final Object now;

  const AnnouncementChanges({
    required this.id,
    required this.logId,
    required this.activityId,
    required this.actorUid,
    required this.actorEmail,
    required this.now,
  });

  /// New ([existing] null) or edited. Edits keep createdAt and createdBy.
  Map<String, Object?> save(AnnouncementDraft draft, Announcement? existing) {
    final title = draft.title.trim();
    final action = existing == null
        ? (draft.published ? 'published' : 'created')
        : existing.published == draft.published
        ? 'updated'
        : (draft.published ? 'published' : 'unpublished');
    final path = 'announcements/$id';
    return {
      '$path/title': title,
      '$path/message': draft.message.trim(),
      '$path/tone': draft.tone.name,
      '$path/published': draft.published,
      '$path/active': draft.published,
      '$path/updatedAt': now,
      if (existing == null) ...{
        '$path/createdAt': now,
        '$path/createdBy': actorEmail,
      },
      ..._logs(title, action, isNew: existing == null),
    };
  }

  Map<String, Object?> delete(String title) => {
    'announcements/$id': null,
    ..._logs(title, 'deleted', isNew: false),
  };

  Map<String, Object?> _logs(
    String title,
    String action, {
    required bool isNew,
  }) {
    final text = switch (action) {
      'created' => 'Saved draft announcement',
      'published' => 'Published announcement',
      'unpublished' => 'Hid announcement',
      'deleted' => 'Removed announcement',
      _ => 'Updated announcement',
    };
    return {
      // Mobile admin: "Announcement logs"
      'announcementLogs/$logId': {
        'announcementId': id,
        'title': title,
        'action': action,
        'actorUid': actorUid,
        'actorEmail': actorEmail,
        'timestamp': now,
      },
      // Web admin: "Activities"
      'activityLogs/$activityId': {
        'type': isNew
            ? 'announcement_created'
            : action == 'deleted'
            ? 'announcement_removed'
            : 'announcement_updated',
        'message': '$text: $title',
        'timestamp': now,
        'actor': actorEmail,
      },
    };
  }
}
