// Taskwarrior stores all dates as ISO 8601 compact UTC: "20260425T120000Z".
// The wui REST API returns RFC 3339 ("2026-04-25T12:00:00Z"); both are handled.

DateTime parseTaskDate(String s) {
  if (s.contains('-')) return DateTime.parse(s).toUtc();
  return DateTime.utc(
    int.parse(s.substring(0, 4)),
    int.parse(s.substring(4, 6)),
    int.parse(s.substring(6, 8)),
    int.parse(s.substring(9, 11)),
    int.parse(s.substring(11, 13)),
    int.parse(s.substring(13, 15)),
  );
}

DateTime? parseTaskDateOrNull(Object? v) =>
    v == null ? null : parseTaskDate(v as String);

/// Formats a DateTime back to Taskwarrior's compact ISO 8601 format.
String formatTaskDate(DateTime dt) {
  final u = dt.toUtc();
  return '${_p(u.year, 4)}${_p(u.month)}${_p(u.day)}'
      'T${_p(u.hour)}${_p(u.minute)}${_p(u.second)}Z';
}

String _p(int n, [int width = 2]) => n.toString().padLeft(width, '0');
