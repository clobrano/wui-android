import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/binary_manager.dart';
import '../data/remote_task_repository.dart';
import '../data/task_repository.dart';
import '../data/taskwarrior_repository.dart';
import '../data/taskwarrior_binary_runner.dart';
import '../domain/task.dart';
import 'settings_provider.dart';

// ── Repository ────────────────────────────────────────────────────────────────

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  final settings = ref.watch(settingsProvider).requireValue;
  if (settings.remoteServerUrl.isNotEmpty) {
    debugPrint('[WUI] Using RemoteTaskRepository: ${settings.remoteServerUrl}');
    return RemoteTaskRepository(baseUrl: settings.remoteServerUrl);
  }
  debugPrint('[WUI] Using TaskwarriorRepository (local binary)');
  return TaskwarriorRepository(
    runner: TaskwarriorBinaryRunner(
      binaryPath: settings.binaryPath.isNotEmpty
          ? settings.binaryPath
          : BinaryManager.binaryPath,
      libDir: BinaryManager.libDir,
    ),
    dataDir: settings.dataDir,
    taskrcPath: settings.taskrcPath,
    homeDir: settings.homeDir,
  );
});

// ── Active filter (user-applied search on top of a tab's base filter) ─────────

class ActiveFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? filter) => state = filter;
  void clear() => state = null;
}

final activeFilterProvider =
    NotifierProvider<ActiveFilterNotifier, String?>(ActiveFilterNotifier.new);

// ── Task list ─────────────────────────────────────────────────────────────────

/// Combines a tab's base filter with any user-applied active filter.
/// Always appends `status.not:recurring` unless the combined filter already
/// references recurring status (so the user can still search for them).
String combineFilters(String baseFilter, String? activeFilter) {
  String combined;
  if (activeFilter == null || activeFilter.trim().isEmpty) {
    combined = baseFilter;
  } else if (baseFilter.trim().isEmpty) {
    combined = activeFilter;
  } else {
    combined = '($baseFilter) $activeFilter';
  }

  // -status:recurring silently drops all results in Taskwarrior 3.4.1;
  // status.not:recurring is the portable equivalent.
  if (combined.contains('status:recurring') || combined.contains('status.not:recurring')) {
    return combined;
  }
  return combined.isEmpty ? 'status.not:recurring' : '$combined status.not:recurring';
}

/// FutureProvider.family keyed on the tab's base filter string.
/// Watches activeFilterProvider so it rebuilds when the user applies a search.
/// To force a refresh call: ref.invalidate(taskListProvider(baseFilter))
final taskListProvider =
    FutureProvider.family<List<Task>, String>((ref, baseFilter) {
  final repo = ref.watch(taskRepositoryProvider);
  final active = ref.watch(activeFilterProvider);
  return repo.getTasks(combineFilters(baseFilter, active));
});

// ── Task detail ───────────────────────────────────────────────────────────────

/// Fetches a single task by UUID. Passes the UUID directly as a filter
/// (e.g. `task <uuid> export`), which works for any task status.
final taskDetailProvider = FutureProvider.family<Task?, String>((ref, uuid) async {
  final repo = ref.watch(taskRepositoryProvider);
  final tasks = await repo.getTasks(uuid);
  return tasks.isEmpty ? null : tasks.first;
});

/// Fetches tasks matching a raw filter string with no active-filter mixing.
/// Used for dependency lookups: caller builds e.g. "(uuid:A or uuid:B)".
final rawTasksProvider = FutureProvider.family<List<Task>, String>((ref, filter) {
  if (filter.isEmpty) return Future.value([]);
  final repo = ref.watch(taskRepositoryProvider);
  return repo.getTasks(filter);
});

// ── Mutation helper ───────────────────────────────────────────────────────────

final taskMutationsProvider = Provider<TaskMutations>((ref) => TaskMutations(ref));

class TaskMutations {
  final Ref _ref;
  const TaskMutations(this._ref);

  TaskRepository get _repo => _ref.read(taskRepositoryProvider);

  Future<void> done(String uuid, String baseFilter) async {
    await _repo.doneTask(uuid);
    _refresh(baseFilter);
  }

  Future<void> delete(String uuid, String baseFilter) async {
    await _repo.deleteTask(uuid);
    _refresh(baseFilter);
  }

  Future<void> add(String args, String baseFilter) async {
    await _repo.addTask(args);
    _refresh(baseFilter);
  }

  Future<void> addAnnotated(
      String args, String annotation, String baseFilter) async {
    await _repo.addTaskAnnotated(args, annotation);
    _refresh(baseFilter);
  }

  Future<void> modify(String uuid, String args, String baseFilter) async {
    await _repo.modifyTask(uuid, args);
    _refresh(baseFilter);
  }

  Future<void> annotate(String uuid, String text, String baseFilter) async {
    await _repo.annotateTask(uuid, text);
    _refresh(baseFilter);
  }

  Future<void> start(String uuid, String baseFilter) async {
    await _repo.startTask(uuid);
    _refresh(baseFilter);
  }

  Future<void> stop(String uuid, String baseFilter) async {
    await _repo.stopTask(uuid);
    _refresh(baseFilter);
  }

  Future<void> undo(String baseFilter) async {
    await _repo.undoLast();
    _refresh(baseFilter);
  }

  // Invalidate the whole family so every open tab refreshes — mutations can
  // affect tasks that appear under any filter (e.g. creating a task shows up
  // in Next; completing one disappears from Next but might appear in Projects).
  // Also invalidate rawTasksProvider so notification scheduling re-triggers.
  void _refresh(String baseFilter) {
    _ref.invalidate(taskListProvider);
    _ref.invalidate(rawTasksProvider);
  }
}
