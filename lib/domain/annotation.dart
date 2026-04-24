import 'task_date.dart';

class Annotation {
  final DateTime entry;
  final String description;

  const Annotation({required this.entry, required this.description});

  factory Annotation.fromJson(Map<String, dynamic> json) => Annotation(
        entry: parseTaskDate(json['entry'] as String),
        description: json['description'] as String? ?? '',
      );
}
