import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/binary_manager.dart';
import '../../domain/app_settings.dart';
import '../../domain/tab_definition.dart';
import '../../providers/calendar_provider.dart';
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
  late final TextEditingController _remoteServerCtrl;
  late final TextEditingController _taskdServerCtrl;
  late final TextEditingController _taskdCredCtrl;
  late final TextEditingController _credentialsPathCtrl;
  late final TextEditingController _calendarNameCtrl;
  late final TextEditingController _calendarTaskFilterCtrl;

  String? _testResult;
  bool _testing = false;
  bool _calendarWorking = false;

  @override
  void initState() {
    super.initState();
    final s = widget.settings;
    _binaryCtrl = TextEditingController(text: s.binaryPath);
    _dataDirCtrl = TextEditingController(text: s.dataDir);
    _taskrcCtrl = TextEditingController(text: s.taskrcPath);
    _homeDirCtrl = TextEditingController(text: s.homeDir);
    _remoteServerCtrl = TextEditingController(text: s.remoteServerUrl);
    _taskdServerCtrl = TextEditingController(text: s.taskdServer);
    _taskdCredCtrl = TextEditingController(text: s.taskdCredentials);
    _credentialsPathCtrl = TextEditingController(text: s.credentialsPath);
    _calendarNameCtrl = TextEditingController(text: s.calendarName);
    _calendarTaskFilterCtrl =
        TextEditingController(text: s.calendarTaskFilter);
  }

  @override
  void dispose() {
    _binaryCtrl.dispose();
    _dataDirCtrl.dispose();
    _taskrcCtrl.dispose();
    _homeDirCtrl.dispose();
    _remoteServerCtrl.dispose();
    _taskdServerCtrl.dispose();
    _taskdCredCtrl.dispose();
    _credentialsPathCtrl.dispose();
    _calendarNameCtrl.dispose();
    _calendarTaskFilterCtrl.dispose();
    super.dispose();
  }

  void _save(AppSettings Function(AppSettings) updater) =>
      ref.read(settingsProvider.notifier).apply(updater);

  Future<void> _testBinary() async {
    if (kIsWeb) return;
    final path = _binaryCtrl.text.trim();
    final bin = path.isNotEmpty ? path : BinaryManager.binaryPath;

    setState(() {
      _testing = true;
      _testResult = null;
    });
    try {
      final env = Map<String, String>.from(Platform.environment);
      if (BinaryManager.libDir.isNotEmpty) env['LD_LIBRARY_PATH'] = BinaryManager.libDir;
      final result = await Process.run(bin, ['--version'], environment: env);
      final out = (result.stdout as String).trim();
      final err = (result.stderr as String).trim();
      setState(() {
        _testResult = out.isNotEmpty
            ? out
            : err.isNotEmpty
                ? 'Error: $err'
                : 'Exit code: ${result.exitCode}';
      });
    } catch (e, st) {
      debugPrint('[WUI] Taskwarrior test failed: $e\n$st');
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
            pickMode: _PickMode.file,
          ),
          _PathTile(
            label: 'Data directory',
            hint: 'Leave empty — uses data.location from .taskrc',
            controller: _dataDirCtrl,
            onSaved: (v) => _save((s) => s.copyWith(dataDir: v)),
            pickMode: _PickMode.directory,
          ),
          _PathTile(
            label: 'Taskrc path',
            hint: 'Leave empty to use ~/.taskrc',
            controller: _taskrcCtrl,
            onSaved: (v) => _save((s) => s.copyWith(taskrcPath: v)),
            pickMode: _PickMode.file,
          ),
          _PathTile(
            label: 'Home directory',
            hint: 'Leave empty to inherit from environment',
            controller: _homeDirCtrl,
            onSaved: (v) => _save((s) => s.copyWith(homeDir: v)),
            pickMode: _PickMode.directory,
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
          _SectionHeader('Remote server (wui)'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Text(
              'Connect to a wui server instead of the local task binary. '
              'Leave empty to use the local binary.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          _PathTile(
            label: 'Server URL',
            hint: 'http://192.168.1.10:7007/api/v1',
            controller: _remoteServerCtrl,
            onSaved: (v) => _save((s) => s.copyWith(remoteServerUrl: v)),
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
          _SectionHeader('Google Calendar'),
          _CalendarSection(
            settings: settings,
            credentialsPathCtrl: _credentialsPathCtrl,
            calendarNameCtrl: _calendarNameCtrl,
            calendarTaskFilterCtrl: _calendarTaskFilterCtrl,
            working: _calendarWorking,
            onSave: _save,
            onWorkingChanged: (v) => setState(() => _calendarWorking = v),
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

enum _PickMode { file, directory }

class _PathTile extends StatelessWidget {
  final String label;
  final String hint;
  final TextEditingController controller;
  final ValueChanged<String> onSaved;
  final _PickMode? pickMode;

  const _PathTile({
    required this.label,
    required this.hint,
    required this.controller,
    required this.onSaved,
    this.pickMode,
  });

  Future<void> _pick() async {
    String? picked;
    if (pickMode == _PickMode.directory) {
      picked = await FilePicker.platform.getDirectoryPath();
    } else {
      final result = await FilePicker.platform.pickFiles(type: FileType.any);
      picked = result?.files.single.path;
    }
    if (picked != null) {
      controller.text = picked;
      onSaved(picked);
    }
  }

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
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (pickMode != null)
                IconButton(
                  icon: Icon(
                    pickMode == _PickMode.directory
                        ? Icons.folder_outlined
                        : Icons.file_open_outlined,
                    size: 18,
                  ),
                  tooltip: pickMode == _PickMode.directory
                      ? 'Pick directory'
                      : 'Pick file',
                  onPressed: _pick,
                ),
              IconButton(
                icon: const Icon(Icons.clear, size: 18),
                tooltip: 'Clear',
                onPressed: () {
                  controller.clear();
                  onSaved('');
                },
              ),
            ],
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

// ── Google Calendar section ───────────────────────────────────────────────────

class _CalendarSection extends ConsumerWidget {
  final AppSettings settings;
  final TextEditingController credentialsPathCtrl;
  final TextEditingController calendarNameCtrl;
  final TextEditingController calendarTaskFilterCtrl;
  final bool working;
  final void Function(AppSettings Function(AppSettings)) onSave;
  final ValueChanged<bool> onWorkingChanged;

  const _CalendarSection({
    required this.settings,
    required this.credentialsPathCtrl,
    required this.calendarNameCtrl,
    required this.calendarTaskFilterCtrl,
    required this.working,
    required this.onSave,
    required this.onWorkingChanged,
  });

  static String _googleSignInErrorMessage(Object e) {
    if (e is PlatformException && e.code == '10') {
      return 'Google Sign-In configuration error (code 10 — DEVELOPER_ERROR).\n'
          'The SHA-1 fingerprint of this build is not registered in Google Cloud Console '
          'for this OAuth client ID. Check Project Settings → SHA certificate fingerprints.';
    }
    return 'Sign-in failed: $e';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSignedIn = ref.watch(calendarAuthProvider);

    Future<void> handleSignIn() async {
      onWorkingChanged(true);
      try {
        await ref.read(calendarSyncProvider.notifier).signIn();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Signed in to Google')),
          );
        }
      } catch (e, st) {
        debugPrint('[WUI] Google Sign-In failed: $e\n$st');
        if (context.mounted) {
          final message = _googleSignInErrorMessage(e);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(message),
              backgroundColor: Theme.of(context).colorScheme.error,
              duration: const Duration(seconds: 10),
            ),
          );
        }
      } finally {
        onWorkingChanged(false);
      }
    }

    Future<void> handleSignOut() async {
      await ref.read(calendarSyncProvider.notifier).signOut();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Signed out from Google')),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          title: const Text('Enable Google Calendar sync'),
          value: settings.calendarEnabled,
          onChanged: (v) =>
              onSave((s) => s.copyWith(calendarEnabled: v)),
        ),
        if (settings.calendarEnabled) ...[
          if (!kIsWeb && Platform.isLinux)
            _PathTile(
              label: 'credentials.json path',
              hint: 'Path to your OAuth desktop credentials file',
              controller: credentialsPathCtrl,
              onSaved: (v) => onSave((s) => s.copyWith(credentialsPath: v)),
              pickMode: _PickMode.file,
            ),
          _PathTile(
            label: 'Calendar name',
            hint: 'Leave empty to use primary calendar',
            controller: calendarNameCtrl,
            onSaved: (v) => onSave((s) => s.copyWith(calendarName: v)),
          ),
          _PathTile(
            label: 'Task filter',
            hint: 'Taskwarrior filter for tasks to sync',
            controller: calendarTaskFilterCtrl,
            onSaved: (v) =>
                onSave((s) => s.copyWith(calendarTaskFilter: v)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                if (working)
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else if (isSignedIn)
                  OutlinedButton.icon(
                    onPressed: handleSignOut,
                    icon: const Icon(Icons.logout, size: 18),
                    label: const Text('Sign out'),
                  )
                else
                  FilledButton.tonal(
                    onPressed: () => handleSignIn(),
                    child: const Text('Sign in with Google'),
                  ),
                if (isSignedIn) ...[
                  const SizedBox(width: 8),
                  const Icon(Icons.check_circle_outline,
                      size: 16, color: Colors.green),
                  const SizedBox(width: 4),
                  Text(
                    'Signed in',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 13),
                  ),
                ],
              ],
            ),
          ),
        ],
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
    final tabs = settings.tabs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Drag to reorder. Next and Waiting are editable. '
                  'Projects and Tags are fixed.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              TextButton.icon(
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add'),
                onPressed: () => _addTab(context, tabs),
              ),
            ],
          ),
        ),
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: tabs.length,
          onReorder: (oldIndex, newIndex) {
            final reordered = List<TabDefinition>.from(tabs);
            if (newIndex > oldIndex) newIndex--;
            reordered.insert(newIndex, reordered.removeAt(oldIndex));
            onSave((s) => s.copyWith(tabs: reordered));
          },
          itemBuilder: (_, i) {
            final tab = tabs[i];
            return ListTile(
              key: ValueKey('tab_$i'),
              dense: true,
              leading: const Icon(Icons.drag_handle, size: 20),
              title: Text(tab.name),
              subtitle: tab.filter.isNotEmpty
                  ? Text(tab.filter, maxLines: 1)
                  : null,
              trailing: tab.isPositionOnly
                  ? const Icon(Icons.lock_outline, size: 16)
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () => _editTab(context, i, tabs),
                        ),
                        if (tab.isDeletable)
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 18),
                            onPressed: () {
                              final updated = List<TabDefinition>.from(tabs)
                                ..removeAt(i);
                              onSave((s) => s.copyWith(tabs: updated));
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

  Future<void> _addTab(BuildContext context, List<TabDefinition> current) async {
    final result = await showDialog<TabDefinition>(
      context: context,
      builder: (_) => const _TabDialog(tab: null),
    );
    if (result == null) return;
    onSave((s) => s.copyWith(tabs: [...current, result]));
  }

  Future<void> _editTab(
      BuildContext context, int index, List<TabDefinition> current) async {
    final result = await showDialog<TabDefinition>(
      context: context,
      builder: (_) => _TabDialog(tab: current[index]),
    );
    if (result == null) return;
    final updated = List<TabDefinition>.from(current)
      ..[index] = result.isDeletable
          ? result
          : TabDefinition(
              name: result.name,
              filter: result.filter,
              sort: result.sort,
              sortReverse: result.sortReverse,
              isGrouping: current[index].isGrouping,
              isPositionOnly: current[index].isPositionOnly,
              isDeletable: current[index].isDeletable,
            );
    onSave((s) => s.copyWith(tabs: updated));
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
