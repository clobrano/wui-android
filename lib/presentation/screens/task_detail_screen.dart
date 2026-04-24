import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../domain/annotation.dart';
import '../../domain/relative_date.dart';
import '../../domain/task.dart';
import '../../providers/task_providers.dart';
import '../widgets/task_color_coding.dart';

class TaskDetailScreen extends ConsumerWidget {
  final String uuid;
  const TaskDetailScreen({super.key, required this.uuid});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(taskDetailProvider(uuid)).when(
      loading: () => Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text('Error')),
        body: Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('$e'))),
      ),
      data: (task) => task == null
          ? Scaffold(
              appBar: AppBar(title: const Text('Not found')),
              body: const Center(child: Text('Task not found.')),
            )
          : _DetailScaffold(task: task, uuid: uuid),
    );
  }
}

// ── Main scaffold ─────────────────────────────────────────────────────────────

class _DetailScaffold extends ConsumerWidget {
  final Task task;
  final String uuid;
  const _DetailScaffold({required this.task, required this.uuid});

  void _refresh(WidgetRef ref) {
    ref.invalidate(taskDetailProvider(uuid));
    ref.invalidate(taskListProvider);
  }

  Future<void> _toggleActive(BuildContext context, WidgetRef ref) async {
    final wasActive = task.isActive;
    final repo = ref.read(taskRepositoryProvider);
    if (wasActive) {
      await repo.stopTask(uuid);
    } else {
      await repo.startTask(uuid);
    }
    _refresh(ref);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(wasActive ? 'Task stopped.' : 'Task started.'),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            await ref.read(taskRepositoryProvider).undoLast();
            _refresh(ref);
          },
        ),
      ));
  }

  Future<void> _addAnnotation(BuildContext context, WidgetRef ref) async {
    final text = await _showAnnotationDialog(context);
    if (text == null || text.isEmpty || !context.mounted) return;
    await ref.read(taskRepositoryProvider).annotateTask(uuid, text);
    _refresh(ref);
  }

  Future<void> _deleteAnnotation(
      BuildContext context, WidgetRef ref, String text) async {
    await ref.read(taskRepositoryProvider).denotateAnnotation(uuid, text);
    _refresh(ref);
  }

  Future<void> _markDone(BuildContext context, WidgetRef ref) async {
    await ref.read(taskRepositoryProvider).doneTask(uuid);
    _refresh(ref);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: const Text('Task completed.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            await ref.read(taskRepositoryProvider).undoLast();
            _refresh(ref);
          },
        ),
      ));
    if (context.mounted) context.pop();
  }

  Future<void> _deleteTask(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete task?'),
        content: Text('"${task.description}"'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await ref.read(taskRepositoryProvider).deleteTask(uuid);
    _refresh(ref);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: const Text('Task deleted.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            await ref.read(taskRepositoryProvider).undoLast();
            _refresh(ref);
          },
        ),
      ));
    context.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final isPending = task.status == 'pending';
    return Scaffold(
      appBar: AppBar(
        title: Text(task.description, overflow: TextOverflow.ellipsis),
        actions: [
          if (isPending)
            IconButton(
              icon: Icon(task.isActive
                  ? Icons.stop_circle_outlined
                  : Icons.play_circle_outlined),
              tooltip: task.isActive ? 'Stop task' : 'Start task',
              onPressed: () => _toggleActive(context, ref),
            ),
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit',
            onPressed: () => context.pushNamed(
              'taskEdit',
              pathParameters: {'uuid': uuid},
              extra: task,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _MetadataCard(task: task),
            _DatesCard(task: task),
            _AnnotationsCard(
              annotations: task.annotations,
              onAdd: () => _addAnnotation(context, ref),
              onDelete: (text) => _deleteAnnotation(context, ref, text),
            ),
            if (task.depends.isNotEmpty)
              _DependenciesCard(depends: task.depends),
            if (task.recur != null) _RecurrenceCard(task: task),
            if (task.udas.isNotEmpty) _UdasCard(udas: task.udas),
            if (isPending)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: Icon(Icons.delete_outline, color: cs.error),
                        label:
                            Text('Delete', style: TextStyle(color: cs.error)),
                        onPressed: () => _deleteTask(context, ref),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        icon: const Icon(Icons.check_circle_outline),
                        label: const Text('Mark done'),
                        onPressed: () => _markDone(context, ref),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Annotation dialog ─────────────────────────────────────────────────────────

Future<String?> _showAnnotationDialog(BuildContext context) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Add annotation'),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLines: 3,
        decoration: const InputDecoration(hintText: 'Note text'),
        textCapitalization: TextCapitalization.sentences,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, controller.text.trim()),
          child: const Text('Add'),
        ),
      ],
    ),
  );
}

// ── Section layout helpers ────────────────────────────────────────────────────

Widget _sectionCard({required String title, required List<Widget> children}) =>
    Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(title,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          const Divider(height: 1),
          ...children,
        ],
      ),
    );

Widget _fieldRow(BuildContext context, String label, Widget value) {
  final cs = Theme.of(context).colorScheme;
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
          ),
        ),
        Expanded(child: value),
      ],
    ),
  );
}

// ── Metadata card ─────────────────────────────────────────────────────────────

class _MetadataCard extends StatelessWidget {
  final Task task;
  const _MetadataCard({required this.task});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return _sectionCard(
      title: 'Details',
      children: [
        _fieldRow(context, 'Status', _StatusChip(status: task.status)),
        _fieldRow(
          context,
          'Description',
          SelectableText(task.description,
              style: Theme.of(context).textTheme.bodyMedium),
        ),
        if (task.project != null)
          _fieldRow(context, 'Project', Text(task.project!)),
        if (task.priority != null)
          _fieldRow(
            context,
            'Priority',
            _PriorityLabel(priority: task.priority!, cs: cs),
          ),
        if (task.tags.isNotEmpty)
          _fieldRow(
            context,
            'Tags',
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: task.tags
                  .map((t) => Chip(
                        label: Text('+$t'),
                        labelStyle: const TextStyle(fontSize: 12),
                        materialTapTargetSize:
                            MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      ))
                  .toList(),
            ),
          ),
        _fieldRow(
          context,
          'Urgency',
          Text(task.urgency.toStringAsFixed(2),
              style: const TextStyle(fontFamily: 'monospace')),
        ),
        _fieldRow(context, 'ID', Text('#${task.id}')),
        _fieldRow(
          context,
          'UUID',
          SelectableText(
            task.uuid,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String status;
  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (bg, fg) = switch (status) {
      'pending' => (cs.primaryContainer, cs.onPrimaryContainer),
      'waiting' => (cs.secondaryContainer, cs.onSecondaryContainer),
      'completed' => (cs.tertiaryContainer, cs.onTertiaryContainer),
      'deleted' => (cs.errorContainer, cs.onErrorContainer),
      _ => (cs.surfaceContainerHigh, cs.onSurface),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

class _PriorityLabel extends StatelessWidget {
  final String priority;
  final ColorScheme cs;
  const _PriorityLabel({required this.priority, required this.cs});

  @override
  Widget build(BuildContext context) {
    final color = priorityBorderColor(priority, cs);
    final label = switch (priority) {
      'H' => 'High',
      'M' => 'Medium',
      'L' => 'Low',
      _ => priority,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (color != null) ...[
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
        ],
        Text(label),
      ],
    );
  }
}

// ── Dates card ────────────────────────────────────────────────────────────────

class _DatesCard extends StatelessWidget {
  final Task task;
  const _DatesCard({required this.task});

  Widget _dateRow(BuildContext context, String label, DateTime dt) =>
      _fieldRow(context, label, Text(formatDateWithRelative(dt)));

  @override
  Widget build(BuildContext context) {
    return _sectionCard(
      title: 'Dates',
      children: [
        _dateRow(context, 'Entry', task.entry),
        if (task.due != null) _dateRow(context, 'Due', task.due!),
        if (task.scheduled != null)
          _dateRow(context, 'Scheduled', task.scheduled!),
        if (task.wait != null) _dateRow(context, 'Wait', task.wait!),
        if (task.start != null) _dateRow(context, 'Started', task.start!),
        if (task.modified != null)
          _dateRow(context, 'Modified', task.modified!),
        if (task.end != null) _dateRow(context, 'Ended', task.end!),
        const SizedBox(height: 8),
      ],
    );
  }
}

// ── Annotations card ──────────────────────────────────────────────────────────

class _AnnotationsCard extends StatelessWidget {
  final List<Annotation> annotations;
  final VoidCallback onAdd;
  final ValueChanged<String> onDelete;
  const _AnnotationsCard({
    required this.annotations,
    required this.onAdd,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
            child: Row(
              children: [
                const Text('Annotations',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const Spacer(),
                TextButton.icon(
                  onPressed: onAdd,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Add'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (annotations.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('No annotations.',
                  style: TextStyle(color: cs.onSurfaceVariant)),
            )
          else
            ...annotations.map(
              (a) => Dismissible(
                key: Key(a.entry.toIso8601String()),
                direction: DismissDirection.endToStart,
                background: Container(
                  color: cs.errorContainer,
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 16),
                  child: Icon(Icons.delete_outline, color: cs.onErrorContainer),
                ),
                confirmDismiss: (_) async {
                  return await showDialog<bool>(
                        context: context,
                        builder: (_) => AlertDialog(
                          title: const Text('Remove annotation?'),
                          content: Text('"${a.description}"'),
                          actions: [
                            TextButton(
                                onPressed: () => Navigator.pop(context, false),
                                child: const Text('Cancel')),
                            FilledButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: const Text('Remove')),
                          ],
                        ),
                      ) ??
                      false;
                },
                onDismissed: (_) => onDelete(a.description),
                child: ListTile(
                  dense: true,
                  leading: SizedBox(
                    width: 56,
                    child: Text(
                      formatRelativeShort(a.entry),
                      style: TextStyle(
                        fontSize: 11,
                        color: cs.onSurfaceVariant,
                        fontFamily: 'monospace',
                      ),
                      textAlign: TextAlign.end,
                    ),
                  ),
                  title: _LinkText(a.description),
                ),
              ),
            ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

// ── Dependencies card ─────────────────────────────────────────────────────────

class _DependenciesCard extends ConsumerWidget {
  final List<String> depends;
  const _DependenciesCard({required this.depends});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = depends.map((u) => 'uuid:$u').join(' or ');
    return ref.watch(rawTasksProvider('($filter)')).when(
      loading: () => _sectionCard(
        title: 'Dependencies',
        children: const [
          Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (depTasks) {
        final cs = Theme.of(context).colorScheme;
        final byUuid = {for (final t in depTasks) t.uuid: t};
        return _sectionCard(
          title: 'Dependencies',
          children: [
            ...depends.map((depUuid) {
              final t = byUuid[depUuid];
              final done = t?.status == 'completed';
              return ListTile(
                dense: true,
                leading: Icon(
                  done
                      ? Icons.check_circle_outline
                      : Icons.radio_button_unchecked,
                  color: done ? cs.tertiary : cs.outline,
                  size: 20,
                ),
                title: Text(
                  t?.description ?? depUuid,
                  style: done
                      ? TextStyle(
                          decoration: TextDecoration.lineThrough,
                          color: cs.onSurfaceVariant,
                        )
                      : null,
                ),
                subtitle: t != null
                    ? Text(
                        t.uuid,
                        style: TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          color: cs.onSurfaceVariant,
                        ),
                      )
                    : null,
              );
            }),
            const SizedBox(height: 4),
          ],
        );
      },
    );
  }
}

// ── Recurrence card ───────────────────────────────────────────────────────────

class _RecurrenceCard extends ConsumerWidget {
  final Task task;
  const _RecurrenceCard({required this.task});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _sectionCard(
      title: 'Recurrence',
      children: [
        if (task.recur != null)
          _fieldRow(context, 'Interval', Text(task.recur!)),
        if (task.rtype != null)
          _fieldRow(context, 'Type', Text(task.rtype!)),
        if (task.until != null)
          _fieldRow(context, 'Until', Text(formatDateWithRelative(task.until!))),
        if (task.parent != null)
          _fieldRow(
            context,
            'Template',
            InkWell(
              onTap: () => context.pushNamed(
                'taskDetail',
                pathParameters: {'uuid': task.parent!},
              ),
              child: Text(
                task.parent!,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.primary,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}

// ── Link-aware text ───────────────────────────────────────────────────────────

class _LinkText extends StatelessWidget {
  final String text;
  const _LinkText(this.text);

  static final _urlRe = RegExp(r'https?://\S+', caseSensitive: false);

  @override
  Widget build(BuildContext context) {
    final linkColor = Theme.of(context).colorScheme.primary;
    final spans = <TextSpan>[];
    int last = 0;
    for (final m in _urlRe.allMatches(text)) {
      if (m.start > last) spans.add(TextSpan(text: text.substring(last, m.start)));
      final url = m.group(0)!;
      spans.add(TextSpan(
        text: url,
        style: TextStyle(color: linkColor, decoration: TextDecoration.underline),
        recognizer: TapGestureRecognizer()
          ..onTap = () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      ));
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
    return Text.rich(TextSpan(children: spans));
  }
}

// ── UDAs card ─────────────────────────────────────────────────────────────────

class _UdasCard extends StatelessWidget {
  final Map<String, String> udas;
  const _UdasCard({required this.udas});

  @override
  Widget build(BuildContext context) {
    return _sectionCard(
      title: 'Custom Fields',
      children: [
        ...udas.entries.map((e) => _fieldRow(context, e.key, Text(e.value))),
        const SizedBox(height: 8),
      ],
    );
  }
}
