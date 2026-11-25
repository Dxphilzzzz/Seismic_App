class Announcement {
  final String id;
  final String title;
  final String message;
  final bool published;
  final int createdAt;
  final int updatedAt;

  const Announcement({
    required this.id,
    required this.title,
    required this.message,
    required this.published,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Announcement.fromData(String id, Object? value) {
    if (value is! Map) {
      throw const FormatException('Announcement data is not an object.');
    }

    final data = <String, Object?>{};
    value.forEach((key, value) {
      if (key is String) data[key] = value;
    });

    final title = data['title'];
    final message = data['message'];
    final published = data['published'];
    final createdAt = data['createdAt'];
    final updatedAt = data['updatedAt'];

    if (title is! String ||
        message is! String ||
        published is! bool ||
        createdAt is! num ||
        updatedAt is! num) {
      throw const FormatException('Announcement data is incomplete.');
    }

    return Announcement(
      id: id,
      title: title,
      message: message,
      published: published,
      createdAt: createdAt.toInt(),
      updatedAt: updatedAt.toInt(),
    );
  }
}

class AnnouncementDraft {
  final String title;
  final String message;
  final bool published;

  const AnnouncementDraft({
    required this.title,
    required this.message,
    required this.published,
  });
}

class AnnouncementLog {
  final String id;
  final String announcementId;
  final String title;
  final String action;
  final String actorUid;
  final String actorEmail;
  final int timestamp;

  const AnnouncementLog({
    required this.id,
    required this.announcementId,
    required this.title,
    required this.action,
    required this.actorUid,
    required this.actorEmail,
    required this.timestamp,
  });

  factory AnnouncementLog.fromData(String id, Object? value) {
    if (value is! Map) {
      throw const FormatException('Announcement log data is not an object.');
    }

    final data = <String, Object?>{};
    value.forEach((key, value) {
      if (key is String) data[key] = value;
    });

    final announcementId = data['announcementId'];
    final title = data['title'];
    final action = data['action'];
    final actorUid = data['actorUid'];
    final actorEmail = data['actorEmail'];
    final timestamp = data['timestamp'];
    const actions = {'created', 'updated', 'published', 'unpublished', 'deleted'};

    if (announcementId is! String ||
        title is! String ||
        action is! String ||
        !actions.contains(action) ||
        actorUid is! String ||
        actorEmail is! String ||
        timestamp is! num) {
      throw const FormatException('Announcement log data is incomplete.');
    }

    return AnnouncementLog(
      id: id,
      announcementId: announcementId,
      title: title,
      action: action,
      actorUid: actorUid,
      actorEmail: actorEmail,
      timestamp: timestamp.toInt(),
    );
  }
}
