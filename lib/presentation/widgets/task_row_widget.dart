import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:go_router/go_router.dart';
import '../../domain/task.dart';
import '../../domain/relative_date.dart';
import '../../providers/task_providers.dart';
import 'task_color_coding.dart';
import 'undo_snackbar.dart';

class TaskRowWidget extends ConsumerWidget {
  final Task task;
  final String baseFilter;
  /// Optional override for long-press. When null the default context menu is shown.
  final VoidCallback? onLongPress;

  const TaskRowWidget({
    super.key,
    required this.task,
    required this.baseFilter,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;

    return Slidable(
      key: ValueKey(task.uuid),
      startActionPane: ActionPane(
        motion: const BehindMotion(),
        extentRatio: 0.25,
        children: [
          SlidableAction(
            onPressed: (_) => _handleDone(context, ref),
            backgroundColor: Colors.green.shade700,
            foregroundColor: Colors.white,
            icon: Icons.check_circle_outline,
            label: 'Done',
          ),
        ],
      ),
      endActionPane: ActionPane(
        motion: const BehindMotion(),
        extentRatio: 0.25,
        children: [
          SlidableAction(
            onPressed: (_) => _handleDelete(context, ref),
            backgroundColor: cs.error,
            foregroundColor: cs.onError,
            icon: Icons.delete_outline,
            label: 'Delete',
          ),
        ],
      ),
      child: _TaskTile(
          task: task, baseFilter: baseFilter, onLongPressOverride: onLongPress),
    );
  }

  Future<void> _handleDone(BuildContext context, WidgetRef ref) async {
    await ref.read(taskMutationsProvider).done(task.uuid, baseFilter);
    if (!context.mounted) return;
    showUndoSnackBar(
      context,
      ref,
      message: 'Task completed.',
      baseFilter: baseFilter,
    );
  }

  Future<void> _handleDelete(BuildContext context, WidgetRef ref) async {
    Slidable.of(context)?.close();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete task?'),
        content: Text(
          '"${task.description}"',
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    await ref.read(taskMutationsProvider).delete(task.uuid, baseFilter);
    if (!context.mounted) return;
    showUndoSnackBar(
      context,
      ref,
      message: 'Task deleted.',
      baseFilter: baseFilter,
    );
  }
}

// ── Inner tile (separated so Slidable.of(context) can find the Slidable) ──────

class _TaskTile extends ConsumerWidget {
  final Task task;
  final String baseFilter;
  final VoidCallback? onLongPressOverride;

  const _TaskTile({
    required this.task,
    required this.baseFilter,
    this.onLongPressOverride,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final bg = rowBackgroundColor(task, cs);
    final border = priorityBorderColor(task.priority, cs);

    return InkWell(
      onTap: () => context.pushNamed(
        'taskDetail',
        pathParameters: {'uuid': task.uuid},
      ),
      onLongPress: onLongPressOverride ?? () => _showContextMenu(context, ref),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          border: border != null
              ? Border(left: BorderSide(color: border, width: 4))
              : null,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (task.isActive) ...[
              Icon(Icons.play_arrow, size: 14, color: cs.primary),
              const SizedBox(width: 4),
            ],
            Expanded(
              child: Opacity(
                opacity: task.isWaiting ? 0.5 : 1.0,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      task.description,
                      style: Theme.of(context)
                          .textTheme
                          .bodyLarge
                          ?.copyWith(fontWeight: FontWeight.w500),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    _buildSubtitle(context, cs),
                  ],
                ),
              ),
            ),
            _buildTrailing(context, cs),
          ],
        ),
      ),
    );
  }

  Widget _buildSubtitle(BuildContext context, ColorScheme cs) {
    final textParts = <String>[];
    if (task.project != null) textParts.add(task.project!);
    textParts.addAll(task.tags.map((t) => '+$t'));

    final hasAnnotations = task.annotations.isNotEmpty;
    final hasDepends = task.depends.isNotEmpty;

    if (textParts.isEmpty && !hasAnnotations && !hasDepends) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        children: [
          if (textParts.isNotEmpty)
            Expanded(
              child: Text(
                textParts.join(' · '),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            )
          else
            const Spacer(),
          if (hasAnnotations) ...[
            const SizedBox(width: 6),
            _MetaBadge(
              icon: Icons.notes,
              count: task.annotations.length,
              color: cs.onSurfaceVariant,
            ),
          ],
          if (hasDepends) ...[
            const SizedBox(width: 6),
            _MetaBadge(
              icon: Icons.link,
              count: task.depends.length,
              color: cs.onSurfaceVariant,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTrailing(BuildContext context, ColorScheme cs) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (task.due != null) ...[
          Text(
            formatRelativeShort(task.due!),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: dueDateColor(task, cs),
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: 2),
        ],
        Text(
          task.urgency.toStringAsFixed(1),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
        ),
      ],
    );
  }

  Future<void> _showContextMenu(BuildContext context, WidgetRef ref) async {
    final mutations = ref.read(taskMutationsProvider);

    await showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                task.description,
                style: Theme.of(context).textTheme.titleSmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Divider(),
            if (task.status == 'pending') ...[
              ListTile(
                leading: Icon(
                  task.isActive
                      ? Icons.stop_circle_outlined
                      : Icons.play_circle_outlined,
                ),
                title: Text(task.isActive ? 'Stop' : 'Start'),
                onTap: () async {
                  Navigator.pop(context);
                  if (task.isActive) {
                    await mutations.stop(task.uuid, baseFilter);
                  } else {
                    await mutations.start(task.uuid, baseFilter);
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.check_circle_outline),
                title: const Text('Mark done'),
                onTap: () async {
                  Navigator.pop(context);
                  await mutations.done(task.uuid, baseFilter);
                  if (context.mounted) {
                    showUndoSnackBar(
                      context,
                      ref,
                      message: 'Task completed.',
                      baseFilter: baseFilter,
                    );
                  }
                },
              ),
            ],
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit'),
              onTap: () {
                Navigator.pop(context);
                context.pushNamed(
                  'taskEdit',
                  pathParameters: {'uuid': task.uuid},
                  extra: task,
                );
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

// ── Metadata badge ────────────────────────────────────────────────────────────

class _MetaBadge extends StatelessWidget {
  final IconData icon;
  final int count;
  final Color color;

  const _MetaBadge({
    required this.icon,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 11, color: color),
        const SizedBox(width: 2),
        Text(
          '$count',
          style: TextStyle(fontSize: 11, color: color),
        ),
      ],
    );
  }
}
