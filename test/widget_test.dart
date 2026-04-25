import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wui_android/app.dart';
import 'package:wui_android/domain/app_settings.dart';
import 'package:wui_android/domain/tab_definition.dart';
import 'package:wui_android/domain/task.dart';
import 'package:wui_android/data/task_repository.dart';
import 'package:wui_android/providers/settings_provider.dart';
import 'package:wui_android/providers/task_providers.dart';
import 'package:wui_android/theme.dart';

// ── Fakes ─────────────────────────────────────────────────────────────────────

final _fakeSettings = AppSettings(
  binaryPath: '/usr/bin/task',
  dataDir: '/tmp/test_task',
  taskrcPath: '/tmp/test_task/.taskrc',
  homeDir: '/tmp',
  tabs: List.from(TabDefinition.defaults),
  columns: const ['id', 'description', 'project', 'priority', 'due'],
  relativeDates: true,
);

class _FakeSettingsNotifier extends SettingsNotifier {
  @override
  Future<AppSettings> build() async => _fakeSettings;
}

class _StubTaskRepository implements TaskRepository {
  @override Future<List<Task>> getTasks([String filter = '']) async => [];
  @override Future<void> addTask(String args) async {}
  @override Future<void> addTaskAnnotated(String args, String annotation) async {}
  @override Future<void> modifyTask(String uuid, String args) async {}
  @override Future<void> doneTask(String uuid) async {}
  @override Future<void> deleteTask(String uuid) async {}
  @override Future<void> annotateTask(String uuid, String text) async {}
  @override Future<void> startTask(String uuid) async {}
  @override Future<void> stopTask(String uuid) async {}
  @override Future<void> undoLast() async {}
  @override Future<List<String>> getProjects() async => [];
  @override Future<List<String>> getTags() async => [];
  @override Future<Map<String, String>> getUdas() async => {};
  @override Future<String> getVersion() async => '3.4.2';
  @override Future<String> sync({String server = '', String credentials = ''}) async => 'Sync complete.';
  @override Future<void> denotateAnnotation(String uuid, String text) async {}
  @override Future<String> exportJson([String filter = '']) async => '[]';
}

Widget buildTestApp() => ProviderScope(
      overrides: [
        settingsProvider.overrideWith(_FakeSettingsNotifier.new),
        taskRepositoryProvider.overrideWithValue(_StubTaskRepository()),
      ],
      child: MaterialApp.router(
        theme: lightTheme(),
        darkTheme: darkTheme(),
        routerConfig: router,
      ),
    );

// ── Tests ─────────────────────────────────────────────────────────────────────

void main() {
  testWidgets('App boots and shows WUI title', (tester) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pump(); // let providers resolve
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('WUI'), findsOneWidget);
  });

  testWidgets('Task list screen has a scaffold and app bar', (tester) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(Scaffold), findsOneWidget);
    expect(find.byType(AppBar), findsOneWidget);
  });

  testWidgets('Tab bar shows built-in tabs', (tester) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Next'), findsOneWidget);
    expect(find.text('Waiting'), findsOneWidget);
    expect(find.text('Projects'), findsOneWidget);
    expect(find.text('Tags'), findsOneWidget);
  });

  testWidgets('Empty state shown when task list is empty', (tester) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Stub returns [] so Next tab should show empty state
    expect(find.text('No pending tasks.\nTap + to add one.'), findsOneWidget);
  });
}
