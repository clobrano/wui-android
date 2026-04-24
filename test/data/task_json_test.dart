import 'package:flutter_test/flutter_test.dart';
import 'package:wui_android/domain/task.dart';
import 'package:wui_android/domain/task_date.dart';

// Minimal valid task JSON as returned by `task export`
const _minimalJson = {
  'id': 1,
  'uuid': 'a1b2c3d4-0000-0000-0000-000000000001',
  'description': 'Buy milk',
  'status': 'pending',
  'urgency': 1.9,
  'entry': '20260422T100000Z',
};

const _fullJson = {
  'id': 2,
  'uuid': 'a1b2c3d4-0000-0000-0000-000000000002',
  'description': 'Write report',
  'project': 'Work',
  'tags': ['urgent', 'office'],
  'priority': 'H',
  'status': 'pending',
  'urgency': 9.2,
  'due': '20260425T120000Z',
  'scheduled': '20260423T090000Z',
  'start': '20260422T110000Z',
  'entry': '20260420T080000Z',
  'modified': '20260422T110000Z',
  'depends': ['a1b2c3d4-0000-0000-0000-000000000001'],
  'annotations': [
    {'entry': '20260421T140000Z', 'description': 'Check last quarter data'},
  ],
  'myuda': 'custom_value',
};

void main() {
  group('Task.fromJson', () {
    test('parses minimal task', () {
      final task = Task.fromJson(_minimalJson);
      expect(task.id, 1);
      expect(task.uuid, 'a1b2c3d4-0000-0000-0000-000000000001');
      expect(task.description, 'Buy milk');
      expect(task.status, 'pending');
      expect(task.urgency, 1.9);
      expect(task.tags, isEmpty);
      expect(task.depends, isEmpty);
      expect(task.annotations, isEmpty);
      expect(task.udas, isEmpty);
      expect(task.project, isNull);
      expect(task.priority, isNull);
    });

    test('parses full task with all fields', () {
      final task = Task.fromJson(_fullJson);
      expect(task.project, 'Work');
      expect(task.tags, ['urgent', 'office']);
      expect(task.priority, 'H');
      expect(task.urgency, 9.2);
    });

    test('parses ISO 8601 compact dates correctly', () {
      final task = Task.fromJson(_fullJson);
      expect(task.due, DateTime.utc(2026, 4, 25, 12, 0, 0));
      expect(task.scheduled, DateTime.utc(2026, 4, 23, 9, 0, 0));
      expect(task.entry, DateTime.utc(2026, 4, 20, 8, 0, 0));
    });

    test('parses depends array', () {
      final task = Task.fromJson(_fullJson);
      expect(task.depends, ['a1b2c3d4-0000-0000-0000-000000000001']);
    });

    test('parses depends as comma-separated string (Taskwarrior 2.x compat)', () {
      final json = Map<String, dynamic>.from(_minimalJson)
        ..['depends'] = 'uuid-a,uuid-b';
      final task = Task.fromJson(json);
      expect(task.depends, ['uuid-a', 'uuid-b']);
    });

    test('parses annotations', () {
      final task = Task.fromJson(_fullJson);
      expect(task.annotations.length, 1);
      expect(task.annotations.first.description, 'Check last quarter data');
      expect(task.annotations.first.entry, DateTime.utc(2026, 4, 21, 14, 0, 0));
    });

    test('collects unknown fields as UDAs', () {
      final task = Task.fromJson(_fullJson);
      expect(task.udas, {'myuda': 'custom_value'});
    });

    test('isActive true when start is set and status is pending', () {
      final task = Task.fromJson(_fullJson);
      expect(task.isActive, isTrue);
    });

    test('isActive false when start is null', () {
      final task = Task.fromJson(_minimalJson);
      expect(task.isActive, isFalse);
    });

    test('isOverdue true when due is in the past', () {
      final json = Map<String, dynamic>.from(_minimalJson)
        ..['due'] = formatTaskDate(DateTime.now().toUtc().subtract(const Duration(days: 1)));
      final task = Task.fromJson(json);
      expect(task.isOverdue, isTrue);
    });

    test('isDueToday true when due is today', () {
      final now = DateTime.now();
      final todayUtc = DateTime.utc(now.year, now.month, now.day, 12, 0, 0);
      final json = Map<String, dynamic>.from(_minimalJson)
        ..['due'] = formatTaskDate(todayUtc);
      final task = Task.fromJson(json);
      expect(task.isDueToday, isTrue);
    });

    test('isDueSoon true when due within 7 days', () {
      final json = Map<String, dynamic>.from(_minimalJson)
        ..['due'] = formatTaskDate(DateTime.now().toUtc().add(const Duration(days: 3)));
      final task = Task.fromJson(json);
      expect(task.isDueSoon, isTrue);
    });
  });

  group('parseTaskDate', () {
    test('parses UTC compact ISO 8601', () {
      final dt = parseTaskDate('20261231T235959Z');
      expect(dt, DateTime.utc(2026, 12, 31, 23, 59, 59));
    });
  });

  group('formatTaskDate', () {
    test('round-trips through parseTaskDate', () {
      final original = DateTime.utc(2026, 4, 25, 12, 30, 0);
      expect(parseTaskDate(formatTaskDate(original)), original);
    });
  });
}
