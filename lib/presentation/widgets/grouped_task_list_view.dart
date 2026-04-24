import 'package:flutter/material.dart';
import '../../domain/task.dart';
import '../../domain/task_grouping.dart';
import '../../theme.dart';
import 'task_row_widget.dart';

enum GroupType { project, tag }

class GroupedTaskListView extends StatefulWidget {
  final List<Task> tasks;
  final GroupType groupType;
  final String baseFilter;

  const GroupedTaskListView({
    super.key,
    required this.tasks,
    required this.groupType,
    required this.baseFilter,
  });

  @override
  State<GroupedTaskListView> createState() => _GroupedTaskListViewState();
}

class _GroupedTaskListViewState extends State<GroupedTaskListView> {
  final Set<String> _collapsed = {};

  void _toggle(String key) => setState(() {
        if (_collapsed.contains(key)) {
          _collapsed.remove(key);
        } else {
          _collapsed.add(key);
        }
      });

  @override
  Widget build(BuildContext context) {
    final groups = widget.groupType == GroupType.project
        ? groupTasksByProject(widget.tasks)
        : groupTasksByTag(widget.tasks);

    if (groups.isEmpty) {
      return _EmptyGroupState(groupType: widget.groupType);
    }

    final sortedKeys = groups.keys.toList()..sort();

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        for (final key in sortedKeys) ...[
          SliverToBoxAdapter(
            child: widget.groupType == GroupType.project
                ? _ProjectGroupHeader(
                    name: key,
                    taskCount: groups[key]!.length,
                    isCollapsed: _collapsed.contains(key),
                    onTap: () => _toggle(key),
                  )
                : _TagGroupHeader(
                    name: key,
                    taskCount: groups[key]!.length,
                    isCollapsed: _collapsed.contains(key),
                    onTap: () => _toggle(key),
                  ),
          ),
          if (!_collapsed.contains(key))
            _TaskSliver(
              tasks: groups[key]!,
              baseFilter: widget.baseFilter,
            ),
        ],
      ],
    );
  }
}

// ── Slivers ───────────────────────────────────────────────────────────────────

class _TaskSliver extends StatelessWidget {
  final List<Task> tasks;
  final String baseFilter;

  const _TaskSliver({required this.tasks, required this.baseFilter});

  @override
  Widget build(BuildContext context) {
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (_, i) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TaskRowWidget(task: tasks[i], baseFilter: baseFilter),
            Divider(height: 1, color: Theme.of(context).dividerColor),
          ],
        ),
        childCount: tasks.length,
      ),
    );
  }
}

// ── Headers ───────────────────────────────────────────────────────────────────

class _ProjectGroupHeader extends StatelessWidget {
  final String name;
  final int taskCount;
  final bool isCollapsed;
  final VoidCallback onTap;

  const _ProjectGroupHeader({
    required this.name,
    required this.taskCount,
    required this.isCollapsed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Container(
        color: cs.surfaceContainerHigh,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Icon(
              isCollapsed ? Icons.chevron_right : Icons.expand_more,
              size: 20,
              color: cs.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                name,
                style: monoStyle.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: cs.onSurface,
                ),
              ),
            ),
            _CountBadge(
              count: taskCount,
              background: cs.secondaryContainer,
              foreground: cs.onSecondaryContainer,
            ),
          ],
        ),
      ),
    );
  }
}

class _TagGroupHeader extends StatelessWidget {
  final String name;
  final int taskCount;
  final bool isCollapsed;
  final VoidCallback onTap;

  const _TagGroupHeader({
    required this.name,
    required this.taskCount,
    required this.isCollapsed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Container(
        color: cs.surfaceContainerHigh,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Icon(
              isCollapsed ? Icons.chevron_right : Icons.expand_more,
              size: 20,
              color: cs.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '#$name',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: cs.primary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
            _CountBadge(
              count: taskCount,
              background: cs.tertiaryContainer,
              foreground: cs.onTertiaryContainer,
            ),
          ],
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  final int count;
  final Color background;
  final Color foreground;

  const _CountBadge({
    required this.count,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '$count',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyGroupState extends StatelessWidget {
  final GroupType groupType;

  const _EmptyGroupState({required this.groupType});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              groupType == GroupType.project
                  ? Icons.folder_outlined
                  : Icons.label_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
            const SizedBox(height: 16),
            Text(
              groupType == GroupType.project
                  ? 'No projects found.'
                  : 'No tags found.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
