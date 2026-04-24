import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/binary_manager.dart';
import '../../domain/app_settings.dart';
import '../../domain/tab_definition.dart';
import '../../providers/settings_provider.dart';

// Available columns the user can pick from.
const _allColumns = [
  'id', 'description', 'project', 'priority', 'due',
  'scheduled', 'tags', 'urgency', 'status', 'modified', 'entry', 'wait',
];

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(settingsProvider).when(
          loading: () => Scaffold(
              appBar: AppBar(title: const Text('Settings')),
              body: const Center(child: CircularProgressIndicator())),
          error: (e, _) => Scaffold(
              appBar: AppBar(title: const Text('Settings')),
              body: Center(child: Text('$e'))),
          data: (settings) => _SettingsBody(settings: settings),
        );
  }
}

// ── Main body ─────────────────────────────────────────────────────────────────

class _SettingsBody extends ConsumerStatefulWidget {
  final AppSettings settings;
  const _SettingsBody({required this.settings});

  @override
  ConsumerState<_SettingsBody> createState() => _SettingsBodyState();
}

class _SettingsBodyState extends ConsumerState<_SettingsBody> {
  late final TextEditingController _binaryCtrl;
  late final TextEditingController _dataDirCtrl;
  late final TextEditingController _taskrcCtrl;
  late final TextEditingController _homeDirCtrl;
  late final TextEditingController _taskdServerCtrl;
  late final TextEditingController _taskdCredCtrl;

  String? _testResult;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    final s = widget.settings;
    _binaryCtrl = TextEditingController(text: s.binaryPath);
    _dataDirCtrl = TextEditingController(text: s.dataDir);
    _taskrcCtrl = TextEditingController(text: s.taskrcPath);
    _homeDirCtrl = TextEditingController(text: s.homeDir);
    _taskdServerCtrl = TextEditingController(text: s.taskdServer);
    _taskdCredCtrl = TextEditingController(text: s.taskdCredentials);
  }

  @override
  void dispose() {
    _binaryCtrl.dispose();
    _dataDirCtrl.dispose();
    _taskrcCtrl.dispose();
    _homeDirCtrl.dispose();
    _taskdServerCtrl.dispose();
    _taskdCredCtrl.dispose();
    super.dispose();
  }

  void _save(AppSettings Function(AppSettings) updater) =>
      ref.read(settingsProvider.notifier).apply(updater);

  Future<void> _testBinary() async {
    final path = _binaryCtrl.text.trim();
    final bin = path.isNotEmpty ? path : BinaryManager.binaryPath;

    setState(() {
      _testing = true;
      _testResult = null;
    });
    try {
      final result = await Process.run(bin, ['--version']);
      final out = (result.stdout as String).trim();
      final err = (result.stderr as String).trim();
      setState(() {
        _testResult = out.isNotEmpty
            ? out
            : err.isNotEmpty
                ? 'Error: $err'
                : 'Exit code: ${result.exitCode}';
      });
    } catch (e) {
      setState(() => _testResult = 'Failed: $e');
    } finally {
      setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).asData?.value ?? widget.settings;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 48),
        children: [
          _SectionHeader('Taskwarrior'),
          _PathTile(
            label: 'Binary path',
            hint: 'Leave empty to use system `task`',
            controller: _binaryCtrl,
            onSaved: (v) => _save((s) => s.copyWith(binaryPath: v)),
          ),
          _PathTile(
            label: 'Data directory',
            hint: 'Leave empty — uses data.location from .taskrc',
            controller: _dataDirCtrl,
            onSaved: (v) => _save((s) => s.copyWith(dataDir: v)),
          ),
          _PathTile(
            label: 'Taskrc path',
            hint: 'Leave empty to use ~/.taskrc',
            controller: _taskrcCtrl,
            onSaved: (v) => _save((s) => s.copyWith(taskrcPath: v)),
          ),
          _PathTile(
            label: 'Home directory',
            hint: 'Leave empty to inherit from environment',
            controller: _homeDirCtrl,
            onSaved: (v) => _save((s) => s.copyWith(homeDir: v)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                OutlinedButton.icon(
                  onPressed: _testing ? null : _testBinary,
                  icon: _testing
                      ? const SizedBox(
                          width: 14, height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.terminal_outlined, size: 18),
                  label: const Text('Test binary'),
                ),
                if (_testResult != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _testResult!,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Divider(),
          _SectionHeader('Display'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Theme',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                        value: 'system',
                        label: Text('System'),
                        icon: Icon(Icons.brightness_auto_outlined, size: 16)),
                    ButtonSegment(
                        value: 'light',
                        label: Text('Light'),
                        icon: Icon(Icons.light_mode_outlined, size: 16)),
                    ButtonSegment(
                        value: 'dark',
                        label: Text('Dark'),
                        icon: Icon(Icons.dark_mode_outlined, size: 16)),
                  ],
                  selected: {settings.themeMode},
                  onSelectionChanged: (sel) =>
                      _save((s) => s.copyWith(themeMode: sel.first)),
                ),
              ],
            ),
          ),
          SwitchListTile(
            title: const Text('Relative dates'),
            subtitle: const Text('Show "2 days ago" instead of full timestamp'),
            value: settings.relativeDates,
            onChanged: (v) => _save((s) => s.copyWith(relativeDates: v)),
          ),
          ListTile(
            title: const Text('Columns'),
            subtitle: Text(settings.columns.join(', ')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showColumnsDialog(context, settings),
          ),
          const Divider(),
          _SectionHeader('Sync server'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Text(
              'Override taskd settings from .taskrc. Leave empty to use .taskrc values.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          _PathTile(
            label: 'Server',
            hint: 'host:port  (e.g. task.example.com:53589)',
            controller: _taskdServerCtrl,
            onSaved: (v) => _save((s) => s.copyWith(taskdServer: v)),
          ),
          _PathTile(
            label: 'Credentials',
            hint: 'Organisation/User/Key',
            controller: _taskdCredCtrl,
            onSaved: (v) => _save((s) => s.copyWith(taskdCredentials: v)),
          ),
          const Divider(),
          _SectionHeader('Custom tabs'),
          _TabsEditor(settings: settings, onSave: _save),
          const Divider(),
          _SectionHeader('About'),
          ListTile(
            title: const Text('WUI for Android'),
            subtitle: const Text('v1.0.0 · Taskwarrior wrapper'),
            leading: const Icon(Icons.info_outline),
          ),
        ],
      ),
    );
  }

  Future<void> _showColumnsDialog(
      BuildContext context, AppSettings settings) async {
    final result = await showDialog<List<String>>(
      context: context,
      builder: (_) => _ColumnsDialog(selected: settings.columns),
    );
    if (result != null) {
      _save((s) => s.copyWith(columns: result));
    }
  }
}

// ── Path tile ─────────────────────────────────────────────────────────────────

class _PathTile extends StatelessWidget {
  final String label;
  final String hint;
  final TextEditingController controller;
  final ValueChanged<String> onSaved;

  const _PathTile({
    required this.label,
    required this.hint,
    required this.controller,
    required this.onSaved,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: const OutlineInputBorder(),
          isDense: true,
          suffixIcon: IconButton(
            icon: const Icon(Icons.clear, size: 18),
            onPressed: () {
              controller.clear();
              onSaved('');
            },
          ),
        ),
        onSubmitted: onSaved,
        onTapOutside: (_) => onSaved(controller.text.trim()),
      ),
    );
  }
}

// ── Section header ────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.primary,
            letterSpacing: 0.5,
          ),
        ),
      );
}

// ── Columns chooser dialog ────────────────────────────────────────────────────

class _ColumnsDialog extends StatefulWidget {
  final List<String> selected;
  const _ColumnsDialog({required this.selected});

  @override
  State<_ColumnsDialog> createState() => _ColumnsDialogState();
}

class _ColumnsDialogState extends State<_ColumnsDialog> {
  late final List<String> _selected;

  @override
  void initState() {
    super.initState();
    _selected = List.from(widget.selected);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Columns'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: _allColumns.map((col) {
            return CheckboxListTile(
              dense: true,
              title: Text(col),
              value: _selected.contains(col),
              onChanged: (checked) {
                setState(() {
                  if (checked == true) {
                    _selected.add(col);
                  } else {
                    _selected.remove(col);
                  }
                });
              },
            );
          }).toList(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _selected.isEmpty
              ? null
              : () => Navigator.pop(context, _selected),
          child: const Text('Apply'),
        ),
      ],
    );
  }
}

// ── Custom tabs editor ────────────────────────────────────────────────────────

class _TabsEditor extends StatelessWidget {
  final AppSettings settings;
  final void Function(AppSettings Function(AppSettings)) onSave;

  const _TabsEditor({required this.settings, required this.onSave});

  @override
  Widget build(BuildContext context) {
    final customTabs = settings.customTabs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Built-in tabs (informational, non-editable)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: Text(
            'Built-in',
            style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ),
        ...TabDefinition.builtIns.map((t) => ListTile(
              dense: true,
              leading: const Icon(Icons.lock_outline, size: 16),
              title: Text(t.name),
              subtitle:
                  t.filter.isNotEmpty ? Text(t.filter, maxLines: 1) : null,
            )),
        const Divider(indent: 16, endIndent: 16),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Row(
            children: [
              Text(
                'Custom',
                style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              const Spacer(),
              TextButton.icon(
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add'),
                onPressed: () => _editTab(context, null, customTabs),
              ),
            ],
          ),
        ),
        if (customTabs.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Text(
              'No custom tabs yet.',
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 13),
            ),
          )
        else
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: customTabs.length,
            onReorder: (oldIndex, newIndex) {
              final reordered = List<TabDefinition>.from(customTabs);
              if (newIndex > oldIndex) newIndex--;
              final item = reordered.removeAt(oldIndex);
              reordered.insert(newIndex, item);
              onSave((s) => s.copyWith(customTabs: reordered));
            },
            itemBuilder: (_, i) {
              final tab = customTabs[i];
              return ListTile(
                key: ValueKey(tab.name + tab.filter),
                dense: true,
                leading: const Icon(Icons.drag_handle, size: 20),
                title: Text(tab.name),
                subtitle: tab.filter.isNotEmpty
                    ? Text(tab.filter, maxLines: 1)
                    : null,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      onPressed: () => _editTab(context, i, customTabs),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, size: 18),
                      onPressed: () {
                        final updated = List<TabDefinition>.from(customTabs)
                          ..removeAt(i);
                        onSave((s) => s.copyWith(customTabs: updated));
                      },
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  Future<void> _editTab(
      BuildContext context, int? index, List<TabDefinition> current) async {
    final existing = index != null ? current[index] : null;
    final result = await showDialog<TabDefinition>(
      context: context,
      builder: (_) => _TabDialog(tab: existing),
    );
    if (result == null) return;
    final updated = List<TabDefinition>.from(current);
    if (index != null) {
      updated[index] = result;
    } else {
      updated.add(result);
    }
    onSave((s) => s.copyWith(customTabs: updated));
  }
}

// ── Tab edit dialog ───────────────────────────────────────────────────────────

class _TabDialog extends StatefulWidget {
  final TabDefinition? tab;
  const _TabDialog({this.tab});

  @override
  State<_TabDialog> createState() => _TabDialogState();
}

class _TabDialogState extends State<_TabDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _filterCtrl;
  late TabSort _sort;
  late bool _sortReverse;

  @override
  void initState() {
    super.initState();
    final t = widget.tab;
    _nameCtrl = TextEditingController(text: t?.name ?? '');
    _filterCtrl = TextEditingController(text: t?.filter ?? '');
    _sort = t?.sort ?? TabSort.urgency;
    _sortReverse = t?.sortReverse ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _filterCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.tab == null ? 'New tab' : 'Edit tab'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Name *',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _filterCtrl,
              decoration: const InputDecoration(
                labelText: 'Filter',
                hintText: 'e.g. project:work +urgent',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<TabSort>(
              value: _sort,
              decoration: const InputDecoration(
                labelText: 'Sort by',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: TabSort.values
                  .map((s) => DropdownMenuItem(
                        value: s,
                        child: Text(_sortLabel(s)),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _sort = v ?? _sort),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('Descending order'),
              value: _sortReverse,
              onChanged: (v) => setState(() => _sortReverse = v ?? _sortReverse),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ValueListenableBuilder(
          valueListenable: _nameCtrl,
          builder: (_, value, __) => FilledButton(
            onPressed: value.text.trim().isEmpty
                ? null
                : () => Navigator.pop(
                      context,
                      TabDefinition(
                        name: _nameCtrl.text.trim(),
                        filter: _filterCtrl.text.trim(),
                        sort: _sort,
                        sortReverse: _sortReverse,
                      ),
                    ),
            child: const Text('Save'),
          ),
        ),
      ],
    );
  }

  String _sortLabel(TabSort s) => switch (s) {
        TabSort.urgency => 'Urgency',
        TabSort.alphabetic => 'Alphabetic',
        TabSort.due => 'Due date',
        TabSort.scheduled => 'Scheduled date',
        TabSort.created => 'Created date',
        TabSort.modified => 'Modified date',
      };
}
