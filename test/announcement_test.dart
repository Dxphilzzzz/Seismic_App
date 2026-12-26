import 'package:flutter_test/flutter_test.dart';
import 'package:seismic_app/models/announcement.dart';
import 'package:seismic_app/services/announcement_changes.dart';
import 'package:seismic_app/services/announcement_service.dart';

void main() {
  group('Announcement.fromData', () {
    test('parses valid Realtime Database data', () {
      final announcement = Announcement.fromData('notice-1', {
        'title': 'Sensor maintenance',
        'message': 'Readings may be delayed.',
        'published': true,
        'createdAt': 1000,
        'updatedAt': 2000.0,
      });

      expect(announcement.id, 'notice-1');
      expect(announcement.title, 'Sensor maintenance');
      expect(announcement.message, 'Readings may be delayed.');
      expect(announcement.published, isTrue);
      expect(announcement.createdAt, 1000);
      expect(announcement.updatedAt, 2000);
    });

    test('rejects incomplete or invalid data', () {
      expect(
        () => Announcement.fromData('notice-2', {'title': 'Missing fields'}),
        throwsFormatException,
      );
      expect(
        () => Announcement.fromData('notice-3', null),
        throwsFormatException,
      );
    });
  });

  test('reads the old web format; one bad record hides nothing', () {
    final all = AnnouncementService.readAll({
      'web': {
        'title': 'From the website',
        'message': 'm',
        'tone': 'warning',
        'active': true,
        'createdAt': 3000,
        'createdBy': 'admin@seismic.app',
      },
      'bad': {'title': 'Missing fields'},
      'mobile': {
        'title': 'From the app',
        'message': 'm',
        'published': false,
        'createdAt': 1000,
        'updatedAt': 2000,
      },
    });
    expect(all.map((a) => a.id), ['web', 'mobile']);
    expect(all.first.published, isTrue);
    expect(all.first.tone, AnnouncementTone.warning);
    expect(all.last.published, isFalse);
    expect(all.last.tone, AnnouncementTone.info);
  });

  test('writes what both apps read; an edit keeps who made it and when', () {
    const changes = AnnouncementChanges(
      id: 'a',
      logId: 'l',
      activityId: 'v',
      actorUid: 'u',
      actorEmail: 'admin@seismic.app',
      now: 5,
    );
    const draft = AnnouncementDraft(
      title: ' T ',
      message: ' M ',
      tone: AnnouncementTone.warning,
      published: true,
    );
    final created = changes.save(draft, null);
    expect(created['announcements/a/title'], 'T');
    expect(created['announcements/a/published'], true);
    expect(created['announcements/a/active'], true);
    expect(created['announcements/a/tone'], 'warning');
    expect(created['announcements/a/createdBy'], 'admin@seismic.app');
    expect((created['announcementLogs/l']! as Map)['action'], 'published');
    expect(
      (created['activityLogs/v']! as Map)['message'],
      'Published announcement: T',
    );

    final edited = changes.save(
      draft,
      Announcement.fromData('a', {
        'title': 'T',
        'message': 'M',
        'active': false,
        'createdAt': 1,
      }),
    );
    expect(edited.keys, isNot(contains('announcements/a/createdAt')));
    expect(edited.keys, isNot(contains('announcements/a/createdBy')));
    expect((edited['announcementLogs/l']! as Map)['action'], 'published');
    expect((edited['activityLogs/v']! as Map)['type'], 'announcement_updated');

    final deleted = changes.delete('T');
    expect(deleted.containsKey('announcements/a'), isTrue);
    expect(deleted['announcements/a'], isNull);
  });

  group('AnnouncementLog.fromData', () {
    test('parses an announcement audit entry', () {
      final log = AnnouncementLog.fromData('log-1', {
        'announcementId': 'notice-1',
        'title': 'Sensor maintenance',
        'action': 'published',
        'actorUid': 'admin-1',
        'actorEmail': 'admin@seismic.app',
        'timestamp': 3000,
      });

      expect(log.id, 'log-1');
      expect(log.announcementId, 'notice-1');
      expect(log.action, 'published');
      expect(log.actorEmail, 'admin@seismic.app');
      expect(log.timestamp, 3000);
    });

    test('rejects invalid action and incomplete audit entries', () {
      expect(
        () => AnnouncementLog.fromData('log-2', {
          'announcementId': 'notice-1',
          'title': 'Sensor maintenance',
          'action': 'restored',
          'actorUid': 'admin-1',
          'actorEmail': 'admin@seismic.app',
          'timestamp': 3000,
        }),
        throwsFormatException,
      );
      expect(
        () => AnnouncementLog.fromData('log-3', null),
        throwsFormatException,
      );
    });
  });
}
