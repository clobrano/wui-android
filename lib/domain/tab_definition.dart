enum TabSort { urgency, alphabetic, due, scheduled, created, modified }

class TabDefinition {
  final String name;
  final String filter;
  final TabSort sort;
  final bool sortReverse;

  // true → shows a project/tag grouping view instead of a flat task list.
  final bool isGrouping;

  // true → user can only reorder; name/filter/sort are fixed (Projects, Tags).
  final bool isPositionOnly;

  // true → user can delete the tab (custom tabs only).
  final bool isDeletable;

  const TabDefinition({
    required this.name,
    required this.filter,
    this.sort = TabSort.urgency,
    this.sortReverse = true,
    this.isGrouping = false,
    this.isPositionOnly = false,
    this.isDeletable = true,
  });

  // ── Defaults ───────────────────────────────────────────────────────────────

  static const next = TabDefinition(
    name: 'Next',
    filter: 'status:pending -WAITING',
    sort: TabSort.urgency,
    sortReverse: true,
    isDeletable: false,
  );

  static const waiting = TabDefinition(
    name: 'Waiting',
    filter: 'status:waiting',
    sort: TabSort.urgency,
    sortReverse: true,
    isDeletable: false,
  );

  static const projects = TabDefinition(
    name: 'Projects',
    filter: '',
    sort: TabSort.alphabetic,
    sortReverse: false,
    isGrouping: true,
    isPositionOnly: true,
    isDeletable: false,
  );

  static const tags = TabDefinition(
    name: 'Tags',
    filter: '',
    sort: TabSort.alphabetic,
    sortReverse: false,
    isGrouping: true,
    isPositionOnly: true,
    isDeletable: false,
  );

  // Seed list for new installs and migration.
  static const defaults = [next, waiting, projects, tags];

  // ── Serialization ──────────────────────────────────────────────────────────

  Map<String, dynamic> toJson() => {
        'name': name,
        'filter': filter,
        'sort': sort.name,
        'sortReverse': sortReverse,
        'isGrouping': isGrouping,
        'isPositionOnly': isPositionOnly,
        'isDeletable': isDeletable,
      };

  factory TabDefinition.fromJson(Map<String, dynamic> json) => TabDefinition(
        name: json['name'] as String,
        filter: json['filter'] as String,
        sort: TabSort.values.firstWhere(
          (s) => s.name == json['sort'],
          orElse: () => TabSort.urgency,
        ),
        sortReverse: json['sortReverse'] as bool? ?? true,
        isGrouping: json['isGrouping'] as bool? ?? false,
        isPositionOnly: json['isPositionOnly'] as bool? ?? false,
        isDeletable: json['isDeletable'] as bool? ?? true,
      );
}
