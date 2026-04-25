import '../domain/task.dart';

abstract class TaskRepository {
  /// Returns tasks matching [filter] (raw Taskwarrior filter string).
  /// An empty [filter] returns all tasks.
  Future<List<Task>> getTasks([String filter = '']);

  Future<void> addTask(String args);

  /// Adds a task and immediately annotates it; used for URL-share tasks.
  Future<void> addTaskAnnotated(String args, String annotation);

  Future<void> modifyTask(String uuid, String args);
  Future<void> doneTask(String uuid);
  Future<void> deleteTask(String uuid);
  Future<void> annotateTask(String uuid, String text);
  Future<void> startTask(String uuid);
  Future<void> stopTask(String uuid);
  Future<void> undoLast();

  Future<List<String>> getProjects();
  Future<List<String>> getTags();

  /// Returns a map of UDA name → label (empty map if no UDAs defined).
  Future<Map<String, String>> getUdas();

  Future<String> getVersion();

  /// Removes the annotation whose description matches [text] exactly.
  Future<void> denotateAnnotation(String uuid, String text);

  /// Returns a JSON string of tasks matching [filter] (from `task export`).
  Future<String> exportJson([String filter = '']);

  /// Runs `task sync` and returns the combined stdout+stderr output.
  Future<String> sync({String server = '', String credentials = ''});
}
