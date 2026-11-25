import 'package:flutter_test/flutter_test.dart';
import 'package:seismic_app/models/announcement.dart';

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
