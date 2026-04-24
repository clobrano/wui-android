import 'task.dart';
import 'tab_definition.dart';

/// Returns a sorted copy of [tasks]. Null dates always sort last,
/// regardless of [reverse].
List<Task> sortTasks(List<Task> tasks, TabSort sort, {required bool reverse}) {
  final sorted = List<Task>.from(tasks);
  sorted.sort((a, b) => _compare(a, b, sort, reverse: reverse));
  return sorted;
}

int _compare(Task a, Task b, TabSort sort, {required bool reverse}) {
  switch (sort) {
    case TabSort.urgency:
      return _dir(a.urgency.compareTo(b.urgency), reverse);
    case TabSort.alphabetic:
      return _dir(
        a.description.toLowerCase().compareTo(b.description.toLowerCase()),
        reverse,
      );
    case TabSort.due:
      return _compareDates(a.due, b.due, reverse);
    case TabSort.scheduled:
      return _compareDates(a.scheduled, b.scheduled, reverse);
    case TabSort.created:
      return _dir(a.entry.compareTo(b.entry), reverse);
    case TabSort.modified:
      return _compareDates(a.modified, b.modified, reverse);
  }
}

int _dir(int cmp, bool reverse) => reverse ? -cmp : cmp;

/// Compares two nullable dates. Nulls are always placed last,
/// independently of [reverse] so the sort direction only affects
/// the order of non-null values.
int _compareDates(DateTime? a, DateTime? b, bool reverse) {
  if (a == null && b == null) return 0;
  if (a == null) return 1;  // null always last
  if (b == null) return -1; // null always last
  return _dir(a.compareTo(b), reverse);
}
