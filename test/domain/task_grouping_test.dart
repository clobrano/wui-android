import 'package:flutter_test/flutter_test.dart';
import 'package:wui_android/domain/task.dart';
import 'package:wui_android/domain/task_grouping.dart';

Task _task({
  String uuid = 'uuid',
  String description = 'Test',
  String? project,
  List<String> tags = const [],
}) =>
    Task(
      id: 1,
      uuid: uuid,
      description: description,
      tags: tags,
      status: 'pending',
      urgency: 1.0,
      entry: DateTime.utc(2026, 1, 1),
      depends: const [],
      annotations: const [],
      udas: const {},
      project: project,
    );

void main() {
  group('groupTasksByProject', () {
    test('groups tasks by project name', () {
      final tasks = [
        _task(uuid: '1', project: 'Work'),
        _task(uuid: '2', project: 'Work'),
        _task(uuid: '3', project: 'Home'),
      ];
      final groups = groupTasksByProject(tasks);
      expect(groups.keys, containsAll(['Work', 'Home']));
      expect(groups['Work']!.length, 2);
      expect(groups['Home']!.length, 1);
    });

    test('excludes tasks with no project', () {
      final tasks = [
        _task(uuid: '1', project: 'Work'),
        _task(uuid: '2', project: null),
      ];
      final groups = groupTasksByProject(tasks);
      expect(groups.keys, ['Work']);
      expect(groups['Work']!.length, 1);
    });

    test('returns empty map when no tasks have projects', () {
      final tasks = [_task(project: null), _task(project: null)];
      expect(groupTasksByProject(tasks), isEmpty);
    });

    test('returns empty map for empty input', () {
      expect(groupTasksByProject([]), isEmpty);
    });
  });

  group('groupTasksByTag', () {
    test('groups tasks by tag', () {
      final tasks = [
        _task(uuid: '1', tags: ['urgent', 'work']),
        _task(uuid: '2', tags: ['urgent']),
        _task(uuid: '3', tags: ['work']),
      ];
      final groups = groupTasksByTag(tasks);
      expect(groups['urgent']!.length, 2);
      expect(groups['work']!.length, 2);
    });

    test('task appears in each of its tag groups', () {
      final t = _task(uuid: '1', tags: ['a', 'b', 'c']);
      final groups = groupTasksByTag([t]);
      expect(groups.keys, containsAll(['a', 'b', 'c']));
      for (final key in ['a', 'b', 'c']) {
        expect(groups[key]!.first.uuid, '1');
      }
    });

    test('excludes tasks with no tags', () {
      final tasks = [
        _task(uuid: '1', tags: ['work']),
        _task(uuid: '2', tags: []),
      ];
      final groups = groupTasksByTag(tasks);
      expect(groups.keys, ['work']);
    });

    test('returns empty map for empty input', () {
      expect(groupTasksByTag([]), isEmpty);
    });
  });
}
