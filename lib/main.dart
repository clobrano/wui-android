import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';
import 'app.dart';
import 'data/binary_manager.dart';
import 'data/settings_repository.dart';
import 'domain/task.dart';
import 'presentation/screens/setup_screen.dart';
import 'providers/calendar_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/sharing_provider.dart';
import 'providers/task_providers.dart';
import 'services/google_auth_service.dart';
import 'services/notification_service.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) => FlutterError.presentError(details);

  if (!kIsWeb && Platform.isLinux) {
    await windowManager.ensureInitialized();
    await windowManager.setPreventClose(true);
  }

  if (!kIsWeb && Platform.isAndroid) {
    if (!await Permission.manageExternalStorage.isGranted) {
      await Permission.manageExternalStorage.request();
    }
  }

  Object? startupError;
  try {
    await BinaryManager.initialize();
    await SettingsRepository().ensureDefaultTaskrc();
  } catch (e, st) {
    debugPrint('[WUI] Startup init failed: $e\n$st');
    startupError = e;
  }

  await NotificationService.instance.init();
  if (!kIsWeb) {
    try {
      await GoogleAuthService.instance.loadStoredState();
    } catch (e, st) {
      debugPrint('[WUI] Calendar auth restore failed: $e\n$st');
    }
  }

  runApp(ProviderScope(child: WuiApp(startupError: startupError)));
}

class WuiApp extends ConsumerStatefulWidget {
  final Object? startupError;
  const WuiApp({super.key, this.startupError});

  @override
  ConsumerState<WuiApp> createState() => _WuiAppState();
}

class _WuiAppState extends ConsumerState<WuiApp>
    with WidgetsBindingObserver, WindowListener {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb && Platform.isLinux) windowManager.addListener(this);
    // Pick up any URL shared before the Flutter engine was fully ready.
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkSharedUrl());
  }

  @override
  void dispose() {
    if (!kIsWeb && Platform.isLinux) windowManager.removeListener(this);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Linux: intercept window close, sync, then actually close.
  @override
  Future<void> onWindowClose() async {
    final settings = ref.read(settingsProvider).asData?.value;
    final needsSync = settings != null &&
        settings.calendarEnabled &&
        GoogleAuthService.instance.isSignedIn;

    if (needsSync) {
      await windowManager.setTitle('WUI — Syncing calendar…');
    }

    await _syncCalendarIfEnabled();
    await windowManager.destroy();
  }

  // Android: sync when the app is sent to background; also pick up any
  // URL that was shared while the app was already running.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!kIsWeb && Platform.isAndroid && state == AppLifecycleState.resumed) {
      _checkSharedUrl();
    }
    if (!kIsWeb && !Platform.isLinux && state == AppLifecycleState.paused) {
      _syncCalendarIfEnabled();
    }
  }

  static const _sharingChannel = MethodChannel('wui/sharing');

  Future<void> _checkSharedUrl() async {
    if (kIsWeb) {
      final params = Uri.base.queryParameters;
      // share_target maps url→share, text→share_text; extract first http URL found.
      String? url = params['share'];
      if (url == null || url.isEmpty) {
        final text = params['share_text'] ?? '';
        final match = RegExp(r'https?://\S+').firstMatch(text);
        url = match?.group(0);
      }
      if (url != null && url.isNotEmpty) {
        ref.read(sharedUrlProvider.notifier).set(url);
      }
      return;
    }
    if (!Platform.isAndroid) return;
    try {
      final url = await _sharingChannel.invokeMethod<String>('getSharedUrl');
      if (url != null && url.isNotEmpty) {
        ref.read(sharedUrlProvider.notifier).set(url);
      }
    } catch (e, st) {
      debugPrint('[WUI] getSharedUrl failed: $e\n$st');
    }
  }

  Future<void> _syncCalendarIfEnabled() async {
    final settings = ref.read(settingsProvider).asData?.value;
    if (settings == null || !settings.calendarEnabled) return;
    if (!GoogleAuthService.instance.isSignedIn) return;
    try {
      await ref
          .read(calendarSyncProvider.notifier)
          .sync()
          .timeout(const Duration(seconds: 30));
    } catch (e, st) {
      debugPrint('[WUI] Background calendar sync failed: $e\n$st');
    }
  }

  @override
  Widget build(BuildContext context) {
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

    if (widget.startupError != null) {
      return MaterialApp(
        title: 'WUI',
        theme: lightTheme(),
        darkTheme: darkTheme(),
        themeMode: themeMode,
        home: SetupScreen(error: widget.startupError!),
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
