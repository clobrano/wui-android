import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../domain/task.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._();
  static NotificationService get instance => _instance;
  NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const _channelId = 'wui_due';
  static const _channelName = 'Due tasks';
  static const _channelDesc = 'Reminders for tasks with an upcoming due date';

  Future<void> init() async {
    if (_initialized) return;
    try {
      tzdata.initializeTimeZones();
      try {
        final localTz = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(localTz));
      } catch (_) {
        // Timezone detection unsupported on this platform; fall back to UTC.
      }

      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      await _plugin.initialize(
          const InitializationSettings(android: androidSettings));

      // Request POST_NOTIFICATIONS permission (Android 13+).
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();

      _initialized = true;
    } catch (_) {
      // Notifications unavailable on this platform (e.g. Linux desktop).
    }
  }

  Future<void> scheduleTaskNotifications(List<Task> tasks) async {
    if (!_initialized) return;

    await _plugin.cancelAll();

    final now = tz.TZDateTime.now(tz.local);

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    for (final task in tasks) {
      if (task.status != 'pending') continue;
      if (task.due == null) continue;

      final due = task.due!.toLocal();
      // Fire at 9:00 AM on the due date.
      final notifTime = tz.TZDateTime(
          tz.local, due.year, due.month, due.day, 9, 0);

      if (notifTime.isBefore(now)) continue; // already past

      final id = task.uuid.hashCode.abs() % 0x7FFFFFFF;
      await _plugin.zonedSchedule(
        id,
        'Due: ${_dueLabel(due)}',
        task.description,
        notifTime,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  String _dueLabel(DateTime due) {
    final today = DateTime.now();
    final dDay = DateTime(due.year, due.month, due.day);
    final tDay = DateTime(today.year, today.month, today.day);
    final diff = dDay.difference(tDay).inDays;
    if (diff == 0) return 'today';
    if (diff == 1) return 'tomorrow';
    return '${due.day}/${due.month}/${due.year}';
  }
}
