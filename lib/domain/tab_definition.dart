enum TabSort { urgency, alphabetic, due, scheduled, created, modified }

class TabDefinition {
  final String name;
  final String filter;
  final TabSort sort;
  final bool sortReverse;
  final bool isBuiltIn;

  // When true this tab shows a grouping view instead of a flat list.
  final bool isGrouping;

  const TabDefinition({
    required this.name,
    required this.filter,
    this.sort = TabSort.urgency,
    this.sortReverse = true,
    this.isBuiltIn = false,
    this.isGrouping = false,
  });

  // ── Built-in tabs ──────────────────────────────────────────────────────────

  static const next = TabDefinition(
    name: 'Next',
    filter: 'status:pending -WAITING',
    sort: TabSort.urgency,
    sortReverse: true,
    isBuiltIn: true,
  );

  static const waiting = TabDefinition(
    name: 'Waiting',
    filter: 'status:waiting',
    sort: TabSort.urgency,
    sortReverse: true,
    isBuiltIn: true,
  );

  static const projects = TabDefinition(
    name: 'Projects',
    filter: '',
    sort: TabSort.alphabetic,
    sortReverse: false,
    isBuiltIn: true,
    isGrouping: true,
  );

  static const tags = TabDefinition(
    name: 'Tags',
    filter: '',
    sort: TabSort.alphabetic,
    sortReverse: false,
    isBuiltIn: true,
    isGrouping: true,
  );

  static const builtIns = [next, waiting, projects, tags];

  // ── Serialization (for custom tabs stored in SharedPreferences) ────────────

  Map<String, dynamic> toJson() => {
        'name': name,
        'filter': filter,
        'sort': sort.name,
        'sortReverse': sortReverse,
      };

  factory TabDefinition.fromJson(Map<String, dynamic> json) => TabDefinition(
        name: json['name'] as String,
        filter: json['filter'] as String,
        sort: TabSort.values.firstWhere(
          (s) => s.name == json['sort'],
          orElse: () => TabSort.urgency,
        ),
        sortReverse: json['sortReverse'] as bool? ?? true,
      );
}
