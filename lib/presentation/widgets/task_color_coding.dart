import 'package:flutter/material.dart';
import '../../domain/task.dart';

// Fixed orange used for "due today" and medium priority — Material 3 has no
// standard orange token so we define our own.
const _orange = Color(0xFFE65100);

/// Background tint for the entire task row, driven by due-date urgency.
/// Returns null for tasks with no due-date signal (no tint applied).
Color? rowBackgroundColor(Task task, ColorScheme cs) {
  if (task.isCompleted) return null;
  if (task.isOverdue) return cs.errorContainer.withValues(alpha: 0.4);
  if (task.isDueToday) return _orange.withValues(alpha: 0.12);
  if (task.isDueSoon) return cs.tertiaryContainer.withValues(alpha: 0.4);
  return null;
}

/// Left-border color indicating priority level.
Color? priorityBorderColor(String? priority, ColorScheme cs) =>
    switch (priority) {
      'H' => cs.error,
      'M' => _orange,
      'L' => cs.tertiary,
      _ => null,
    };

/// Text / icon color for due-date labels.
Color dueDateColor(Task task, ColorScheme cs) {
  if (task.isOverdue) return cs.error;
  if (task.isDueToday) return _orange;
  if (task.isDueSoon) return cs.tertiary;
  return cs.onSurfaceVariant;
}

/// Text color for inline priority badge.
Color priorityTextColor(String? priority, ColorScheme cs) =>
    switch (priority) {
      'H' => cs.error,
      'M' => _orange,
      'L' => cs.tertiary,
      _ => cs.onSurfaceVariant,
    };
