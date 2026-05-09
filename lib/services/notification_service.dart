import 'package:flutter/foundation.dart';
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

  static const _dueChannelId = 'wui_due';
  static const _dueChannelName = 'Due tasks';
  static const _dueChannelDesc = 'Reminders for tasks with an upcoming due date';

  static const _scheduledChannelId = 'wui_scheduled';
  static const _scheduledChannelName = 'Scheduled tasks';
  static const _scheduledChannelDesc = 'Reminders when a task is scheduled to start';

  Future<void> init() async {
    if (_initialized) return;
    try {
      tzdata.initializeTimeZones();
      try {
        final tzInfo = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
      } catch (e, st) {
        debugPrint('[WUI] Timezone detection failed, using UTC: $e\n$st');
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
    } catch (e, st) {
      debugPrint('[WUI] Notifications init failed: $e\n$st');
    }
  }

  Future<void> scheduleTaskNotifications(List<Task> tasks) async {
    if (!_initialized) return;

    await _plugin.cancelAll();

    final now = tz.TZDateTime.now(tz.local);

    const dueDetails = NotificationDetails(
      android: AndroidNotificationDetails(
        _dueChannelId,
        _dueChannelName,
        channelDescription: _dueChannelDesc,
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    const scheduledDetails = NotificationDetails(
      android: AndroidNotificationDetails(
        _scheduledChannelId,
        _scheduledChannelName,
        channelDescription: _scheduledChannelDesc,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );

    for (final task in tasks) {
      if (task.status != 'pending') continue;

      final baseId = task.uuid.hashCode.abs() & 0x3FFFFFFF;

      if (task.due != null) {
        final due = task.due!.toLocal();
        final notifTime =
            tz.TZDateTime(tz.local, due.year, due.month, due.day, 9, 0);
        if (notifTime.isAfter(now)) {
          await _plugin.zonedSchedule(
            baseId,
            'Due: ${_dateLabel(due)}',
            task.description,
            notifTime,
            dueDetails,
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
        }
      }

      if (task.scheduled != null) {
        final sched = task.scheduled!.toLocal();
        final notifTime =
            tz.TZDateTime(tz.local, sched.year, sched.month, sched.day, 9, 0);
        if (notifTime.isAfter(now)) {
          await _plugin.zonedSchedule(
            baseId | 0x40000000, // high bit distinguishes from due-date ID
            'Scheduled: ${_dateLabel(sched)}',
            task.description,
            notifTime,
            scheduledDetails,
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
        }
      }
    }
  }

  String _dateLabel(DateTime date) {
    final today = DateTime.now();
    final dDay = DateTime(date.year, date.month, date.day);
    final tDay = DateTime(today.year, today.month, today.day);
    final diff = dDay.difference(tDay).inDays;
    if (diff == 0) return 'today';
    if (diff == 1) return 'tomorrow';
    return '${date.day}/${date.month}/${date.year}';
  }
}
