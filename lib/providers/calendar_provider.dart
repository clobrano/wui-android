import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:googleapis/calendar/v3.dart';

import '../services/google_auth_service.dart';
import '../services/google_calendar_service.dart';
import 'settings_provider.dart';
import 'task_providers.dart';

// Whether the user is currently signed in to Google.
class _CalendarAuthNotifier extends Notifier<bool> {
  @override
  bool build() => GoogleAuthService.instance.isSignedIn;

  void refresh() => state = GoogleAuthService.instance.isSignedIn;
}

final calendarAuthProvider =
    NotifierProvider<_CalendarAuthNotifier, bool>(_CalendarAuthNotifier.new);

// Runs a calendar sync and exposes the result.
class CalendarSyncNotifier
    extends AsyncNotifier<CalendarSyncResult?> {
  @override
  Future<CalendarSyncResult?> build() async => null;

  Future<void> sync() async {
    state = const AsyncValue.loading();
    try {
      final settings = ref.read(settingsProvider).requireValue;
      if (settings.remoteServerUrl.isNotEmpty) {
        state = const AsyncData(null);
        return;
      }
      final authClient =
          await GoogleAuthService.instance.getAuthClient(settings.credentialsPath);
      if (authClient == null) {
        state = AsyncError(
            Exception('Not signed in to Google'), StackTrace.current);
        return;
      }

      final rawFilter = settings.calendarTaskFilter;
      final calFilter = (rawFilter.contains('status:recurring') || rawFilter.contains('status.not:recurring'))
          ? rawFilter
          : rawFilter.isEmpty
              ? 'status.not:recurring'
              : '$rawFilter status.not:recurring';
      final tasks = await ref.read(rawTasksProvider(calFilter).future);

      final result = await GoogleCalendarService.instance.syncTasks(
        calendarApi: CalendarApi(authClient),
        tasks: tasks,
        calendarName: settings.calendarName,
      );
      authClient.close();

      state = AsyncData(result);
    } catch (e, st) {
      debugPrint('[WUI] Calendar sync error: $e\n$st');
      state = AsyncError(e, st);
    }
  }

  Future<void> signIn() async {
    final settings = ref.read(settingsProvider).requireValue;
    await GoogleAuthService.instance.signIn(settings.credentialsPath);
    ref.read(calendarAuthProvider.notifier).refresh();
  }

  Future<void> signOut() async {
    await GoogleAuthService.instance.signOut();
    ref.read(calendarAuthProvider.notifier).refresh();
    state = const AsyncData(null);
  }
}

final calendarSyncProvider =
    AsyncNotifierProvider<CalendarSyncNotifier, CalendarSyncResult?>(
        CalendarSyncNotifier.new);
