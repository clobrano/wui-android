import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'task_providers.dart';

/// Projects list — loaded once per session, cached by Riverpod.
final projectsProvider = FutureProvider<List<String>>((ref) {
  return ref.watch(taskRepositoryProvider).getProjects();
});

/// Tags list — loaded once per session.
final tagsProvider = FutureProvider<List<String>>((ref) {
  return ref.watch(taskRepositoryProvider).getTags();
});

/// UDA definitions — loaded once per session.
final udasProvider = FutureProvider<Map<String, String>>((ref) {
  return ref.watch(taskRepositoryProvider).getUdas();
});
