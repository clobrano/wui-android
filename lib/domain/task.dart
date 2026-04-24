import 'annotation.dart';
import 'task_date.dart';

// Standard Taskwarrior JSON fields — anything else is treated as a UDA.
const _knownFields = {
  'id', 'uuid', 'description', 'project', 'tags', 'priority', 'status',
  'urgency', 'due', 'scheduled', 'wait', 'start', 'entry', 'modified',
  'end', 'depends', 'annotations', 'mask', 'imask', 'parent', 'recur',
  'until', 'rtype',
};

class Task {
  final int id;
  final String uuid;
  final String description;
  final String? project;
  final List<String> tags;
  final String? priority; // 'H', 'M', 'L', or null
  final String status;    // 'pending', 'waiting', 'completed', 'deleted'
  final double urgency;
  final DateTime? due;
  final DateTime? scheduled;
  final DateTime? wait;
  final DateTime? start;
  final DateTime entry;
  final DateTime? modified;
  final DateTime? end;
  final List<String> depends; // UUIDs of blocking tasks
  final List<Annotation> annotations;
  final Map<String, String> udas;

  // Recurrence fields
  final String? recur;   // e.g. "weekly", "1month"
  final String? rtype;   // "periodic" or "chained"
  final String? parent;  // UUID of the template task
  final DateTime? until; // recurrence end date

  const Task({
    required this.id,
    required this.uuid,
    required this.description,
    this.project,
    required this.tags,
    this.priority,
    required this.status,
    required this.urgency,
    this.due,
    this.scheduled,
    this.wait,
    this.start,
    required this.entry,
    this.modified,
    this.end,
    required this.depends,
    required this.annotations,
    required this.udas,
    this.recur,
    this.rtype,
    this.parent,
    this.until,
  });

  factory Task.fromJson(Map<String, dynamic> json) {
    // Collect UDA values: any key not in the known set
    final udas = <String, String>{};
    for (final key in json.keys) {
      if (!_knownFields.contains(key)) {
        udas[key] = json[key].toString();
      }
    }

    // depends can be a JSON array of UUIDs (Taskwarrior 3.x)
    // or a comma-separated string (older versions)
    final rawDepends = json['depends'];
    List<String> depends;
    if (rawDepends == null) {
      depends = const [];
    } else if (rawDepends is List) {
      depends = List<String>.from(rawDepends);
    } else {
      depends = (rawDepends as String)
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }

    final rawAnnotations = json['annotations'] as List<dynamic>?;

    return Task(
      id: (json['id'] as num).toInt(),
      uuid: json['uuid'] as String,
      description: json['description'] as String,
      project: json['project'] as String?,
      tags: List<String>.from(json['tags'] as List? ?? []),
      priority: json['priority'] as String?,
      status: json['status'] as String,
      urgency: (json['urgency'] as num?)?.toDouble() ?? 0.0,
      due: parseTaskDateOrNull(json['due']),
      scheduled: parseTaskDateOrNull(json['scheduled']),
      wait: parseTaskDateOrNull(json['wait']),
      start: parseTaskDateOrNull(json['start']),
      entry: parseTaskDate(json['entry'] as String),
      modified: parseTaskDateOrNull(json['modified']),
      end: parseTaskDateOrNull(json['end']),
      depends: depends,
      annotations: rawAnnotations
              ?.map((a) => Annotation.fromJson(a as Map<String, dynamic>))
              .toList() ??
          [],
      udas: udas,
      recur: json['recur'] as String?,
      rtype: json['rtype'] as String?,
      parent: json['parent'] as String?,
      until: parseTaskDateOrNull(json['until']),
    );
  }

  bool get isActive => start != null && status == 'pending';
  bool get isWaiting => status == 'waiting';
  bool get isCompleted => status == 'completed';

  bool get isOverdue {
    if (due == null) return false;
    return due!.isBefore(DateTime.now().toUtc()) && !isCompleted;
  }

  bool get isDueToday {
    if (due == null) return false;
    final now = DateTime.now();
    final d = due!.toLocal();
    return d.year == now.year && d.month == now.month && d.day == now.day;
  }

  bool get isDueSoon {
    if (due == null || isOverdue) return false;
    return due!.isBefore(DateTime.now().toUtc().add(const Duration(days: 7)));
  }
}
