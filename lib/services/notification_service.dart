import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Local notifications: they work only while the app is open or still running
/// in the background. They are not push messages.
class NotificationService {
  static const _id = 0; // one fixed id: a new alarm replaces the old one
  static final _plugin = FlutterLocalNotificationsPlugin();

  static Future<void> init() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_quake'),
        iOS: DarwinInitializationSettings(),
      ),
    );
  }

  /// Android 13+ asks the person once.
  static Future<void> requestPermission() async {
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
  }

  static Future<void> showAlarm({
    required String title,
    required String body,
  }) async {
    // Silent channel: AlarmSound plays the alarm. The channel only vibrates.
    final android = AndroidNotificationDetails(
      'earthquake_alarm',
      'Earthquake alarm',
      channelDescription: 'Strong shaking (PEIS IV or higher)',
      importance: Importance.max,
      priority: Priority.max,
      category: AndroidNotificationCategory.alarm,
      visibility: NotificationVisibility.public,
      playSound: false,
      vibrationPattern: Int64List.fromList([0, 600, 300, 600, 300, 600]),
    );
    try {
      await _plugin.show(
        id: _id,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(android: android),
      );
    } catch (error) {
      debugPrint('Notification not shown: $error');
    }
  }

  static Future<void> cancelAlarm() async {
    try {
      await _plugin.cancel(id: _id);
    } catch (error) {
      debugPrint('Notification not removed: $error');
    }
  }
}
