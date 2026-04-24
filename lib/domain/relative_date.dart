import 'package:intl/intl.dart';

/// Compact relative label for task list rows: "today", "tmrw", "3d", "2w ago"
String formatRelativeShort(DateTime dt) {
  final now = DateTime.now();
  final diff = dt.toLocal().difference(now);
  final absDays = diff.inDays.abs();

  if (diff.isNegative) {
    if (absDays == 0) return 'now';
    if (absDays == 1) return '1d ago';
    if (absDays < 7) return '${absDays}d ago';
    if (absDays < 30) return '${(absDays / 7).floor()}w ago';
    return '${(absDays / 30).floor()}mo ago';
  } else {
    if (absDays == 0) return 'today';
    if (absDays == 1) return 'tmrw';
    if (absDays < 7) return '${absDays}d';
    if (absDays < 30) return '${(absDays / 7).floor()}w';
    return '${(absDays / 30).floor()}mo';
  }
}

/// Long relative label for detail views: "3 days from now", "yesterday"
String formatRelativeLong(DateTime dt) {
  final now = DateTime.now();
  final diff = dt.toLocal().difference(now);
  final absDays = diff.inDays.abs();

  if (diff.isNegative) {
    if (absDays == 0) return 'just now';
    if (absDays == 1) return 'yesterday';
    if (absDays < 7) return '$absDays days ago';
    if (absDays < 30) return '${(absDays / 7).floor()} weeks ago';
    return '${(absDays / 30).floor()} months ago';
  } else {
    if (absDays == 0) return 'today';
    if (absDays == 1) return 'tomorrow';
    if (absDays < 7) return 'in $absDays days';
    if (absDays < 30) return 'in ${(absDays / 7).floor()} weeks';
    return 'in ${(absDays / 30).floor()} months';
  }
}

/// Combined display for detail views: "Apr 25, 2026 · 3 days from now"
String formatDateWithRelative(DateTime dt) {
  final absolute = DateFormat('MMM d, yyyy').format(dt.toLocal());
  final relative = formatRelativeLong(dt);
  return '$absolute · $relative';
}
