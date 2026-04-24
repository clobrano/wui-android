import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app.dart';
import 'data/binary_manager.dart';
import 'data/settings_repository.dart';
import 'domain/task.dart';
import 'presentation/screens/setup_screen.dart';
import 'providers/settings_provider.dart';
import 'providers/task_providers.dart';
import 'services/google_auth_service.dart';
import 'services/notification_service.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) => FlutterError.presentError(details);

  Object? startupError;
  try {
    await BinaryManager.initialize();
    await SettingsRepository().ensureDefaultTaskrc();
  } catch (e) {
    startupError = e;
  }

  await NotificationService.instance.init();
  try {
    await GoogleAuthService.instance.loadStoredState();
  } catch (_) {
    // Non-fatal: app works without calendar auth.
  }

  runApp(ProviderScope(child: WuiApp(startupError: startupError)));
}

class WuiApp extends ConsumerWidget {
  final Object? startupError;
  const WuiApp({super.key, this.startupError});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themePref =
        ref.watch(settingsProvider).asData?.value.themeMode ?? 'system';
    final themeMode = switch (themePref) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

    // Re-schedule due-date notifications whenever the pending task list changes.
    ref.listen<AsyncValue<List<Task>>>(
      rawTasksProvider('status:pending'),
      (_, next) => next.whenData(
        NotificationService.instance.scheduleTaskNotifications,
      ),
    );

    if (startupError != null) {
      return MaterialApp(
        title: 'WUI',
        theme: lightTheme(),
        darkTheme: darkTheme(),
        themeMode: themeMode,
        home: SetupScreen(error: startupError!),
      );
    }

    return MaterialApp.router(
      title: 'WUI',
      theme: lightTheme(),
      darkTheme: darkTheme(),
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
