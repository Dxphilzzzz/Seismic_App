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
}
