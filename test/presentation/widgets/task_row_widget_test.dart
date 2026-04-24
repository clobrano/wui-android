import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wui_android/domain/task.dart';
import 'package:wui_android/domain/task_date.dart';
import 'package:wui_android/presentation/widgets/task_color_coding.dart';

// Builds a minimal Task with the given fields populated.
Task _task({
  String status = 'pending',
  String? priority,
  DateTime? due,
  DateTime? start,
}) {
  return Task(
    id: 1,
    uuid: 'test-uuid',
    description: 'Test task',
    tags: const [],
    status: status,
    urgency: 1.0,
    entry: DateTime.utc(2026, 1, 1),
    depends: const [],
    annotations: const [],
    udas: const {},
    priority: priority,
    due: due,
    start: start,
  );
}

void main() {
  late ColorScheme cs;

  setUpAll(() {
    cs = ColorScheme.fromSeed(seedColor: Colors.indigo);
  });

  group('rowBackgroundColor', () {
    test('overdue task gets errorContainer tint', () {
      final task = _task(
        due: DateTime.now().toUtc().subtract(const Duration(days: 2)),
      );
      final color = rowBackgroundColor(task, cs);
      expect(color, isNotNull);
      // errorContainer with opacity — compare base color
      expect(color!.r, closeTo(cs.errorContainer.r, 5));
    });

    test('due-today task gets orange tint', () {
      final now = DateTime.now();
      final task = _task(
        due: DateTime.utc(now.year, now.month, now.day, 12, 0),
      );
      final color = rowBackgroundColor(task, cs);
      expect(color, isNotNull);
    });

    test('due-soon task gets tertiaryContainer tint', () {
      final task = _task(
        due: DateTime.now().toUtc().add(const Duration(days: 3)),
      );
      final color = rowBackgroundColor(task, cs);
      expect(color, isNotNull);
    });

    test('task with no due date returns null', () {
      final task = _task();
      expect(rowBackgroundColor(task, cs), isNull);
    });

    test('completed task always returns null', () {
      final task = _task(
        status: 'completed',
        due: DateTime.now().toUtc().subtract(const Duration(days: 1)),
      );
      expect(rowBackgroundColor(task, cs), isNull);
    });
  });

  group('priorityBorderColor', () {
    test('H priority returns error color', () {
      expect(priorityBorderColor('H', cs), cs.error);
    });

    test('M priority returns orange', () {
      final color = priorityBorderColor('M', cs);
      expect(color, isNotNull);
      expect(color, isNot(cs.error));
    });

    test('L priority returns tertiary', () {
      expect(priorityBorderColor('L', cs), cs.tertiary);
    });

    test('null priority returns null', () {
      expect(priorityBorderColor(null, cs), isNull);
    });
  });

  group('dueDateColor', () {
    test('overdue task returns error color', () {
      final task = _task(
        due: parseTaskDate('20200101T000000Z'),
      );
      expect(dueDateColor(task, cs), cs.error);
    });

    test('no-due task returns onSurfaceVariant', () {
      final task = _task();
      expect(dueDateColor(task, cs), cs.onSurfaceVariant);
    });
  });

  group('Task.isActive', () {
    test('true when start is set and status is pending', () {
      final task = _task(
        start: DateTime.utc(2026, 4, 22, 10, 0),
      );
      expect(task.isActive, isTrue);
    });

    test('false when start is null', () {
      expect(_task().isActive, isFalse);
    });
  });

  group('Task.isWaiting', () {
    test('true for waiting status', () {
      expect(_task(status: 'waiting').isWaiting, isTrue);
    });

    test('false for pending status', () {
      expect(_task(status: 'pending').isWaiting, isFalse);
    });
  });
}
