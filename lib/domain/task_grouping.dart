import 'task.dart';

/// Groups tasks by their project field. Tasks without a project are excluded.
Map<String, List<Task>> groupTasksByProject(List<Task> tasks) {
  final result = <String, List<Task>>{};
  for (final task in tasks) {
    if (task.project != null && task.project!.isNotEmpty) {
      result.putIfAbsent(task.project!, () => []).add(task);
    }
  }
  return result;
}

/// Groups tasks by their tags. A task with multiple tags appears in each group.
Map<String, List<Task>> groupTasksByTag(List<Task> tasks) {
  final result = <String, List<Task>>{};
  for (final task in tasks) {
    for (final tag in task.tags) {
      result.putIfAbsent(tag, () => []).add(task);
    }
  }
  return result;
}
