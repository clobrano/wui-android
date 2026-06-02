import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../data/taskwarrior_binary_runner.dart';
import '../../domain/shared_task_data.dart';
import '../../domain/task.dart';
import '../../providers/autocomplete_provider.dart';
import '../../providers/task_providers.dart';
import '../widgets/date_field_widget.dart';
import '../widgets/raw_input_field.dart';

enum TaskFormMode { create, modify }

enum _InputMode { raw, form }

// Format a DateTime for Taskwarrior: date-only when time is midnight, otherwise
// full ISO datetime (local time).
String _fmtDate(DateTime dt) {
  final local = dt.toLocal();
  if (local.hour == 0 && local.minute == 0 && local.second == 0) {
    return DateFormat('yyyy-MM-dd').format(local);
  }
  return DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(local);
}

class TaskFormScreen extends ConsumerStatefulWidget {
  final TaskFormMode mode;
  final Task? task;
  final SharedTaskData? sharedData;

  const TaskFormScreen({
    super.key,
    required this.mode,
    this.task,
    this.sharedData,
  });

  @override
  ConsumerState<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends ConsumerState<TaskFormScreen> {
  // Default to form mode when pre-filled from a share intent.
  late _InputMode _inputMode;

  // Raw mode
  late final TextEditingController _rawController;

  // Form mode
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _descController;
  late final TextEditingController _projectController;
  late final TextEditingController _tagInputController;
  final List<String> _tags = [];
  late final List<String> _originalTags;
  String? _priority;
  DateTime? _due;
  DateTime? _scheduled;
  DateTime? _wait;
  final List<String> _depends = [];
  late final List<String> _originalDepends;
  late final TextEditingController _recurCtrl;
  String? _rtype;
  DateTime? _until;

  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final t = widget.task;
    final sd = widget.sharedData;

    if (sd?.previewFailed == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Could not fetch link data automatically — please fill in the details.'),
          duration: Duration(seconds: 5),
        ));
      });
    }

    // Use form mode only when we have a title but no URL UDA to embed.
    _inputMode = (sd != null && sd.url == null) ? _InputMode.form : _InputMode.raw;

    final desc = sd?.description ?? t?.description ?? '';
    final proj = sd?.project ?? t?.project ?? '';

    // Pre-fill raw controller: "'[Xm] Title' project:readitlater.short url:https://..."
    if (sd != null) {
      final parts = <String>[];
      if (sd.description != null) parts.add("'${sd.description}'");
      if (sd.project != null) parts.add('project:${sd.project}');
      if (sd.url != null) parts.add('url:${sd.url}');
      final rawText = parts.join(' ');
      // When description is missing, put cursor at start so the user types
      // their title before the pre-filled URL:... attribute.
      _rawController = sd.description != null
          ? TextEditingController(text: rawText)
          : TextEditingController.fromValue(TextEditingValue(
              text: rawText,
              selection: const TextSelection.collapsed(offset: 0),
            ));
    } else {
      _rawController = TextEditingController(
        text: t != null ? _taskToRaw(t) : '',
      );
    }

    _descController = TextEditingController(text: desc);
    _projectController = TextEditingController(text: proj);
    _tagInputController = TextEditingController();

    _originalTags = List.from(t?.tags ?? []);
    _tags.addAll(t?.tags ?? []);
    _originalDepends = List.from(t?.depends ?? []);
    _depends.addAll(t?.depends ?? []);
    _recurCtrl = TextEditingController(text: t?.recur ?? '');
    _rtype = t?.rtype;
    _until = t?.until;
    _priority = t?.priority;
    _due = t?.due;
    _scheduled = t?.scheduled;
    _wait = t?.wait;
  }

  @override
  void dispose() {
    _rawController.dispose();
    _descController.dispose();
    _projectController.dispose();
    _tagInputController.dispose();
    _recurCtrl.dispose();
    super.dispose();
  }

  // ── Serialisation ─────────────────────────────────────────────────────────

  String _taskToRaw(Task t) {
    final buf = StringBuffer("'${t.description}'");
    if (t.project != null) buf.write(' project:${t.project}');
    for (final tag in t.tags) buf.write(' +$tag');
    if (t.priority != null) buf.write(' priority:${t.priority}');
    if (t.due != null) buf.write(' due:${_fmtDate(t.due!)}');
    if (t.scheduled != null) buf.write(' scheduled:${_fmtDate(t.scheduled!)}');
    if (t.wait != null) buf.write(' wait:${_fmtDate(t.wait!)}');
    if (t.depends.isNotEmpty) {
      buf.write(' depends:${t.depends.join(',')}');
    }
    if (t.recur != null) buf.write(' recur:${t.recur}');
    if (t.rtype != null) buf.write(' rtype:${t.rtype}');
    if (t.until != null) buf.write(' until:${_fmtDate(t.until!)}');
    return buf.toString();
  }

  String _formToCreateArgs() {
    final parts = <String>[];
    final desc = _descController.text.trim();
    if (desc.isNotEmpty) parts.add("'$desc'");
    final proj = _projectController.text.trim();
    if (proj.isNotEmpty) parts.add('project:$proj');
    for (final t in _tags) parts.add('+$t');
    if (_priority != null) parts.add('priority:$_priority');
    if (_due != null) parts.add('due:${_fmtDate(_due!)}');
    if (_scheduled != null) parts.add('scheduled:${_fmtDate(_scheduled!)}');
    if (_wait != null) parts.add('wait:${_fmtDate(_wait!)}');
    if (_depends.isNotEmpty) {
      parts.add('depends:${_depends.join(',')}');
    }
    final recur = _recurCtrl.text.trim();
    if (recur.isNotEmpty) parts.add('recur:$recur');
    if (_rtype != null) parts.add('rtype:$_rtype');
    if (_until != null) parts.add('until:${_fmtDate(_until!)}');
    return parts.join(' ');
  }

  String _formToModifyArgs() {
    final t = widget.task!;
    final parts = <String>[];

    // Description (always update to current value)
    final desc = _descController.text.trim();
    if (desc.isNotEmpty) parts.add("'$desc'");

    // Project
    final proj = _projectController.text.trim();
    parts.add(proj.isEmpty ? 'project:' : 'project:$proj');

    // Tags: compute diff
    final oldSet = _originalTags.toSet();
    final newSet = _tags.toSet();
    for (final added in newSet.difference(oldSet)) parts.add('+$added');
    for (final removed in oldSet.difference(newSet)) parts.add('-$removed');

    // Priority
    if (_priority != t.priority) {
      parts.add(_priority == null ? 'priority:' : 'priority:$_priority');
    }

    // Due
    final dueStr = _due != null ? _fmtDate(_due!) : null;
    final origDueStr = t.due != null ? _fmtDate(t.due!) : null;
    if (dueStr != origDueStr) {
      parts.add(dueStr == null ? 'due:' : 'due:$dueStr');
    }

    // Scheduled
    final schedStr = _scheduled != null ? _fmtDate(_scheduled!) : null;
    final origSchedStr = t.scheduled != null ? _fmtDate(t.scheduled!) : null;
    if (schedStr != origSchedStr) {
      parts.add(schedStr == null ? 'scheduled:' : 'scheduled:$schedStr');
    }

    // Wait
    final waitStr = _wait != null ? _fmtDate(_wait!) : null;
    final origWaitStr = t.wait != null ? _fmtDate(t.wait!) : null;
    if (waitStr != origWaitStr) {
      parts.add(waitStr == null ? 'wait:' : 'wait:$waitStr');
    }

    // Depends
    final oldDeps = _originalDepends.toSet();
    final newDeps = _depends.toSet();
    if (oldDeps != newDeps) {
      parts.add(_depends.isEmpty ? 'depends:' : 'depends:${_depends.join(',')}');
    }

    // Recur
    final recurStr = _recurCtrl.text.trim();
    final origRecur = t.recur ?? '';
    if (recurStr != origRecur) {
      parts.add(recurStr.isEmpty ? 'recur:' : 'recur:$recurStr');
    }

    // Rtype
    if (_rtype != t.rtype) {
      parts.add(_rtype == null ? 'rtype:' : 'rtype:$_rtype');
    }

    // Until
    final untilStr = _until != null ? _fmtDate(_until!) : null;
    final origUntilStr = t.until != null ? _fmtDate(t.until!) : null;
    if (untilStr != origUntilStr) {
      parts.add(untilStr == null ? 'until:' : 'until:$untilStr');
    }

    return parts.join(' ');
  }

  // ── Submit ────────────────────────────────────────────────────────────────

  Future<void> _submit() async {
    String args;
    if (_inputMode == _InputMode.raw) {
      args = _rawController.text.trim();
    } else {
      if (!_formKey.currentState!.validate()) return;
      args = widget.mode == TaskFormMode.create
          ? _formToCreateArgs()
          : _formToModifyArgs();
    }
    if (args.isEmpty) return;

    setState(() => _submitting = true);
    try {
      final mutations = ref.read(taskMutationsProvider);
      if (widget.mode == TaskFormMode.create) {
        final annotation = widget.sharedData?.annotation;
        if (annotation != null) {
          await mutations.addAnnotated(args, annotation, '');
        } else {
          await mutations.add(args, '');
        }
      } else {
        final uuid = widget.task!.uuid;
        await mutations.modify(uuid, args, '');
        ref.invalidate(taskDetailProvider(uuid));
      }
      if (mounted) context.pop();
    } on TaskwarriorException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: Theme.of(context).colorScheme.error),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isCreate = widget.mode == TaskFormMode.create;
    return Scaffold(
      appBar: AppBar(
        title: Text(isCreate ? 'New task' : 'Edit task'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SegmentedButton<_InputMode>(
              segments: const [
                ButtonSegment(
                  value: _InputMode.raw,
                  label: Text('Raw'),
                  icon: Icon(Icons.code, size: 16),
                ),
                ButtonSegment(
                  value: _InputMode.form,
                  label: Text('Form'),
                  icon: Icon(Icons.list_alt_outlined, size: 16),
                ),
              ],
              selected: {_inputMode},
              onSelectionChanged: (sel) =>
                  setState(() => _inputMode = sel.first),
            ),
          ),
        ),
        actions: [
          if (_submitting)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.check),
              tooltip: isCreate ? 'Create' : 'Save',
              onPressed: _submit,
            ),
        ],
      ),
      body: _inputMode == _InputMode.raw
          ? RawInputField(controller: _rawController)
          : _FormBody(
              formKey: _formKey,
              descController: _descController,
              projectController: _projectController,
              tagInputController: _tagInputController,
              tags: _tags,
              priority: _priority,
              due: _due,
              scheduled: _scheduled,
              wait: _wait,
              depends: _depends,
              recurCtrl: _recurCtrl,
              rtype: _rtype,
              until: _until,
              onTagAdded: (tag) => setState(() => _tags.add(tag)),
              onTagRemoved: (tag) => setState(() => _tags.remove(tag)),
              onPriorityChanged: (p) => setState(() => _priority = p),
              onDueChanged: (d) => setState(() => _due = d),
              onScheduledChanged: (d) => setState(() => _scheduled = d),
              onWaitChanged: (d) => setState(() => _wait = d),
              onDependAdded: (uuid) => setState(() => _depends.add(uuid)),
              onDependRemoved: (uuid) => setState(() => _depends.remove(uuid)),
              onRtypeChanged: (v) => setState(() => _rtype = v),
              onUntilChanged: (d) => setState(() => _until = d),
            ),
    );
  }
}

// ── Form body ─────────────────────────────────────────────────────────────────

class _FormBody extends ConsumerWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController descController;
  final TextEditingController projectController;
  final TextEditingController tagInputController;
  final List<String> tags;
  final String? priority;
  final DateTime? due;
  final DateTime? scheduled;
  final DateTime? wait;
  final List<String> depends;
  final TextEditingController recurCtrl;
  final String? rtype;
  final DateTime? until;
  final ValueChanged<String> onTagAdded;
  final ValueChanged<String> onTagRemoved;
  final ValueChanged<String?> onPriorityChanged;
  final ValueChanged<DateTime?> onDueChanged;
  final ValueChanged<DateTime?> onScheduledChanged;
  final ValueChanged<DateTime?> onWaitChanged;
  final ValueChanged<String> onDependAdded;
  final ValueChanged<String> onDependRemoved;
  final ValueChanged<String?> onRtypeChanged;
  final ValueChanged<DateTime?> onUntilChanged;

  const _FormBody({
    required this.formKey,
    required this.descController,
    required this.projectController,
    required this.tagInputController,
    required this.tags,
    required this.priority,
    required this.due,
    required this.scheduled,
    required this.wait,
    required this.depends,
    required this.recurCtrl,
    required this.rtype,
    required this.until,
    required this.onTagAdded,
    required this.onTagRemoved,
    required this.onPriorityChanged,
    required this.onDueChanged,
    required this.onScheduledChanged,
    required this.onWaitChanged,
    required this.onDependAdded,
    required this.onDependRemoved,
    required this.onRtypeChanged,
    required this.onUntilChanged,
  });

  void _addTag(String tag) {
    final t = tag.trim().replaceAll(' ', '_');
    if (t.isNotEmpty && !tags.contains(t)) onTagAdded(t);
    tagInputController.clear();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(projectsProvider).asData?.value ?? [];

    return Form(
      key: formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Description
          TextFormField(
            controller: descController,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Description *',
              border: OutlineInputBorder(),
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Required' : null,
          ),
          const SizedBox(height: 16),

          // Project
          Autocomplete<String>(
            initialValue: TextEditingValue(text: projectController.text),
            optionsBuilder: (tv) {
              final q = tv.text.toLowerCase();
              if (q.isEmpty) return const [];
              return projects.where((p) => p.toLowerCase().contains(q));
            },
            onSelected: (p) => projectController.text = p,
            fieldViewBuilder:
                (context, fieldController, focusNode, onSubmitted) =>
                    TextFormField(
              controller: fieldController,
              focusNode: focusNode,
              decoration: const InputDecoration(
                labelText: 'Project',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => projectController.text = v,
            ),
          ),
          const SizedBox(height: 16),

          // Tags
          InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Tags',
              border: OutlineInputBorder(),
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (tags.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: tags
                        .map((t) => InputChip(
                              label: Text(t),
                              onDeleted: () => onTagRemoved(t),
                              visualDensity: VisualDensity.compact,
                            ))
                        .toList(),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: tagInputController,
                        decoration: const InputDecoration(
                          hintText: 'Add tag…',
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding:
                              EdgeInsets.symmetric(vertical: 8),
                        ),
                        onSubmitted: _addTag,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add, size: 18),
                      onPressed: () => _addTag(tagInputController.text),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Priority
          DropdownButtonFormField<String>(
            value: priority,
            decoration: const InputDecoration(
              labelText: 'Priority',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: null, child: Text('None')),
              DropdownMenuItem(value: 'H', child: Text('High')),
              DropdownMenuItem(value: 'M', child: Text('Medium')),
              DropdownMenuItem(value: 'L', child: Text('Low')),
            ],
            onChanged: onPriorityChanged,
          ),
          const SizedBox(height: 16),

          // Due date
          DateFieldWidget(
            label: 'Due',
            value: due,
            onChanged: onDueChanged,
          ),
          const SizedBox(height: 16),

          // Scheduled date
          DateFieldWidget(
            label: 'Scheduled',
            value: scheduled,
            onChanged: onScheduledChanged,
          ),
          const SizedBox(height: 16),

          // Wait date
          DateFieldWidget(
            label: 'Wait until',
            value: wait,
            onChanged: onWaitChanged,
          ),
          const SizedBox(height: 16),

          // Dependencies
          _DependencyField(
            depends: depends,
            onAdded: onDependAdded,
            onRemoved: onDependRemoved,
          ),
          const SizedBox(height: 16),

          // Recurrence
          TextFormField(
            controller: recurCtrl,
            decoration: const InputDecoration(
              labelText: 'Recur',
              hintText: 'e.g. weekly, 2weeks, monthly',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),

          DropdownButtonFormField<String>(
            value: rtype,
            decoration: const InputDecoration(
              labelText: 'Recur type',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: null, child: Text('Default')),
              DropdownMenuItem(value: 'periodic', child: Text('Periodic')),
              DropdownMenuItem(value: 'chained', child: Text('Chained')),
              DropdownMenuItem(
                  value: 'singleinstance',
                  child: Text('Single instance')),
            ],
            onChanged: onRtypeChanged,
          ),
          const SizedBox(height: 16),

          DateFieldWidget(
            label: 'Until',
            value: until,
            onChanged: onUntilChanged,
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

// ── Dependency field ──────────────────────────────────────────────────────────

class _DependencyField extends ConsumerWidget {
  final List<String> depends;
  final ValueChanged<String> onAdded;
  final ValueChanged<String> onRemoved;

  const _DependencyField({
    required this.depends,
    required this.onAdded,
    required this.onRemoved,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Resolve UUIDs to descriptions for display
    final filter = depends.isEmpty
        ? ''
        : depends.map((u) => 'uuid:$u').join(' or ');
    final resolved = depends.isEmpty
        ? const AsyncData<List<Task>>([])
        : ref.watch(rawTasksProvider('($filter)'));
    final byUuid = {
      for (final t in resolved.asData?.value ?? <Task>[]) t.uuid: t.description,
    };

    return InputDecorator(
      decoration: InputDecoration(
        labelText: 'Depends on',
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        suffixIcon: IconButton(
          icon: const Icon(Icons.add, size: 18),
          tooltip: 'Search tasks',
          onPressed: () => _pickTask(context, ref),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (depends.isNotEmpty)
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: depends.map((uuid) {
                final label = byUuid[uuid] ?? uuid.substring(0, 8);
                return InputChip(
                  label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                  onDeleted: () => onRemoved(uuid),
                  visualDensity: VisualDensity.compact,
                );
              }).toList(),
            ),
          if (depends.isEmpty)
            Text(
              'Tap + to add a blocking task',
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _pickTask(BuildContext context, WidgetRef ref) async {
    final uuid = await showDialog<String>(
      context: context,
      builder: (_) => _TaskPickerDialog(exclude: depends),
    );
    if (uuid != null) onAdded(uuid);
  }
}

// ── Task picker dialog ────────────────────────────────────────────────────────

class _TaskPickerDialog extends ConsumerStatefulWidget {
  final List<String> exclude;
  const _TaskPickerDialog({required this.exclude});

  @override
  ConsumerState<_TaskPickerDialog> createState() => _TaskPickerDialogState();
}

class _TaskPickerDialogState extends ConsumerState<_TaskPickerDialog> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = _query.trim().isEmpty
        ? 'status:pending'
        : 'status:pending description.contains:${_query.trim()}';
    final tasks = ref.watch(taskListProvider(filter));

    return AlertDialog(
      title: const Text('Select dependency'),
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _searchCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Search tasks…',
                prefixIcon: Icon(Icons.search, size: 18),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 280,
              child: tasks.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('$e')),
                data: (list) {
                  final filtered = list
                      .where((t) => !widget.exclude.contains(t.uuid))
                      .toList();
                  if (filtered.isEmpty) {
                    return const Center(child: Text('No tasks found.'));
                  }
                  return ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final t = filtered[i];
                      return ListTile(
                        dense: true,
                        title: Text(t.description, maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        subtitle: t.project != null ? Text(t.project!) : null,
                        onTap: () => Navigator.pop(context, t.uuid),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
