import 'package:flutter_test/flutter_test.dart';
import 'package:wui_android/domain/tab_definition.dart';
import 'package:wui_android/domain/task.dart';
import 'package:wui_android/domain/task_sort.dart';

Task _task({
  String uuid = 'uuid',
  String description = 'Test',
  double urgency = 1.0,
  DateTime? due,
  DateTime? scheduled,
  DateTime? modified,
  DateTime? entry,
}) =>
    Task(
      id: 1,
      uuid: uuid,
      description: description,
      tags: const [],
      status: 'pending',
      urgency: urgency,
      entry: entry ?? DateTime.utc(2026, 1, 1),
      due: due,
      scheduled: scheduled,
      modified: modified,
      depends: const [],
      annotations: const [],
      udas: const {},
    );

void main() {
  group('sortTasks', () {
    test('urgency ascending', () {
      final tasks = [
        _task(uuid: 'a', urgency: 3.0),
        _task(uuid: 'b', urgency: 1.0),
        _task(uuid: 'c', urgency: 2.0),
      ];
      final sorted = sortTasks(tasks, TabSort.urgency, reverse: false);
      expect(sorted.map((t) => t.uuid), ['b', 'c', 'a']);
    });

    test('urgency descending', () {
      final tasks = [
        _task(uuid: 'a', urgency: 1.0),
        _task(uuid: 'b', urgency: 3.0),
        _task(uuid: 'c', urgency: 2.0),
      ];
      final sorted = sortTasks(tasks, TabSort.urgency, reverse: true);
      expect(sorted.map((t) => t.uuid), ['b', 'c', 'a']);
    });

    test('alphabetic ascending', () {
      final tasks = [
        _task(uuid: 'a', description: 'Zebra'),
        _task(uuid: 'b', description: 'apple'),
        _task(uuid: 'c', description: 'mango'),
      ];
      final sorted = sortTasks(tasks, TabSort.alphabetic, reverse: false);
      expect(sorted.map((t) => t.uuid), ['b', 'c', 'a']);
    });

    test('due date ascending — nulls last', () {
      final tasks = [
        _task(uuid: 'a', due: DateTime.utc(2026, 3, 1)),
        _task(uuid: 'b'), // no due
        _task(uuid: 'c', due: DateTime.utc(2026, 1, 1)),
      ];
      final sorted = sortTasks(tasks, TabSort.due, reverse: false);
      expect(sorted.map((t) => t.uuid), ['c', 'a', 'b']);
    });

    test('due date descending — nulls still last', () {
      final tasks = [
        _task(uuid: 'a', due: DateTime.utc(2026, 1, 1)),
        _task(uuid: 'b'), // no due
        _task(uuid: 'c', due: DateTime.utc(2026, 3, 1)),
      ];
      final sorted = sortTasks(tasks, TabSort.due, reverse: true);
      expect(sorted.map((t) => t.uuid), ['c', 'a', 'b']);
    });

    test('created date ascending', () {
      final tasks = [
        _task(uuid: 'a', entry: DateTime.utc(2026, 3, 1)),
        _task(uuid: 'b', entry: DateTime.utc(2026, 1, 1)),
      ];
      final sorted = sortTasks(tasks, TabSort.created, reverse: false);
      expect(sorted.map((t) => t.uuid), ['b', 'a']);
    });

    test('does not mutate input list', () {
      final tasks = [
        _task(uuid: 'a', urgency: 2.0),
        _task(uuid: 'b', urgency: 1.0),
      ];
      sortTasks(tasks, TabSort.urgency, reverse: false);
      expect(tasks.first.uuid, 'a');
    });
  });
}
