import 'package:googleapis/calendar/v3.dart';

import '../domain/task.dart';

const _uuidPrefix = 'Taskwarrior UUID: ';

class CalendarSyncResult {
  final int created;
  final int updated;
  final int deleted;
  const CalendarSyncResult({
    required this.created,
    required this.updated,
    required this.deleted,
  });

  @override
  String toString() =>
      'Created: $created  Updated: $updated  Deleted: $deleted';
}

class GoogleCalendarService {
  static final GoogleCalendarService instance = GoogleCalendarService._();
  GoogleCalendarService._();

  Future<CalendarSyncResult> syncTasks({
    required CalendarApi calendarApi,
    required List<Task> tasks,
    required String calendarName,
  }) async {
    final calendarId = await _resolveCalendarId(calendarApi, calendarName);
    final existingEvents = await _fetchWuiEvents(calendarApi, calendarId);

    final eventByUuid = <String, Event>{};
    for (final event in existingEvents) {
      final uuid = _extractUuid(event.description);
      if (uuid != null) eventByUuid[uuid] = event;
    }

    int created = 0, updated = 0, deleted = 0;
    final taskUuids = <String>{};

    for (final task in tasks) {
      if (task.due == null && task.scheduled == null) continue;
      taskUuids.add(task.uuid);

      final desired = _taskToEvent(task);

      if (eventByUuid.containsKey(task.uuid)) {
        final existing = eventByUuid[task.uuid]!;
        if (_needsUpdate(existing, desired)) {
          desired.id = existing.id;
          await calendarApi.events.update(desired, calendarId, existing.id!);
          updated++;
        }
      } else {
        await calendarApi.events.insert(desired, calendarId);
        created++;
      }
    }

    for (final entry in eventByUuid.entries) {
      if (!taskUuids.contains(entry.key)) {
        await calendarApi.events.delete(calendarId, entry.value.id!);
        deleted++;
      }
    }

    return CalendarSyncResult(
        created: created, updated: updated, deleted: deleted);
  }

  // ── Private helpers ──────────────────────────────────────────────────────────

  Future<String> _resolveCalendarId(
      CalendarApi api, String calendarName) async {
    if (calendarName.isEmpty) return 'primary';
    final list = await api.calendarList.list();
    final match = list.items?.firstWhere(
      (c) => c.summary == calendarName,
      orElse: () => CalendarListEntry()..id = 'primary',
    );
    return match?.id ?? 'primary';
  }

  Future<List<Event>> _fetchWuiEvents(
      CalendarApi api, String calendarId) async {
    final result = <Event>[];
    String? pageToken;
    do {
      final page = await api.events.list(
        calendarId,
        pageToken: pageToken,
        timeMin: DateTime.now().subtract(const Duration(days: 365)).toUtc(),
        timeMax: DateTime.now().add(const Duration(days: 365 * 5)).toUtc(),
        singleEvents: true,
      );
      for (final event in page.items ?? []) {
        if (event.description != null &&
            event.description!.contains(_uuidPrefix)) {
          result.add(event);
        }
      }
      pageToken = page.nextPageToken;
    } while (pageToken != null);
    return result;
  }

  Event _taskToEvent(Task task) {
    final eventDate = (task.due ?? task.scheduled)!;
    final isAllDay =
        eventDate.hour == 0 && eventDate.minute == 0 && eventDate.second == 0;

    // Prefix completed tasks with a checkmark, matching the WUI CLI format.
    final summary = task.status == 'completed'
        ? '✓ ${task.description}'
        : task.description;

    // Build description matching WUI CLI format.
    final tags = task.tags.join(', ');
    final description = '$_uuidPrefix${task.uuid}\n\n'
        'Project: ${task.project ?? ''}\n'
        'Tags: $tags\n'
        'Status: ${task.status}';

    final event = Event()
      ..summary = summary
      ..description = description
      ..colorId = _priorityColorId(task.priority);

    if (isAllDay) {
      final local = eventDate.toLocal();
      final dateOnly = DateTime(local.year, local.month, local.day);
      event.start = EventDateTime()..date = dateOnly;
      event.end = EventDateTime()..date = dateOnly;
    } else {
      // Timed events use 15-minute duration, matching the WUI CLI.
      event.start = EventDateTime()..dateTime = eventDate.toUtc();
      event.end = EventDateTime()
        ..dateTime = eventDate.toUtc().add(const Duration(minutes: 15));
    }

    // Reminder logic matching the WUI CLI:
    // - both due and scheduled set, scheduled < due → popup at (due − scheduled) minutes before
    // - scheduled >= due, or only scheduled set (no due) → 15-minute default popup
    // - no scheduled → use calendar default reminders
    if (task.scheduled != null) {
      int minutes = 15;
      String? warning;
      if (task.due != null) {
        final diff = task.due!.difference(task.scheduled!).inMinutes;
        if (diff > 0) {
          minutes = diff.clamp(1, 40320);
        } else {
          warning = '⚠️ WARNING: Scheduled time is after due time!';
        }
      }
      final desc = warning != null ? '$description\n\n$warning' : description;
      event.description = desc;
      event.reminders = EventReminders()
        ..useDefault = false
        ..overrides = [
          EventReminder()
            ..method = 'popup'
            ..minutes = minutes,
        ];
    } else {
      event.reminders = EventReminders()..useDefault = true;
    }

    return event;
  }

  String? _priorityColorId(String? priority) => switch (priority) {
        'H' => '11', // Tomato (red)
        'M' => '5',  // Banana (yellow)
        _ => null,
      };

  bool _needsUpdate(Event existing, Event desired) {
    if (existing.summary != desired.summary) return true;
    if (existing.colorId != desired.colorId) return true;
    if (existing.description != desired.description) return true;
    final eStart = existing.start?.dateTime?.toIso8601String() ??
        existing.start?.date?.toIso8601String();
    final dStart = desired.start?.dateTime?.toIso8601String() ??
        desired.start?.date?.toIso8601String();
    if (eStart != dStart) return true;
    final eMinutes = existing.reminders?.useDefault == false
        ? existing.reminders?.overrides?.firstOrNull?.minutes
        : null;
    final dMinutes = desired.reminders?.useDefault == false
        ? desired.reminders?.overrides?.firstOrNull?.minutes
        : null;
    return eMinutes != dMinutes;
  }

  String? _extractUuid(String? description) {
    if (description == null) return null;
    final idx = description.indexOf(_uuidPrefix);
    if (idx == -1) return null;
    final rest = description.substring(idx + _uuidPrefix.length).trim();
    return rest.length >= 36 ? rest.substring(0, 36) : null;
  }
}
