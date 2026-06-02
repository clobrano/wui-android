import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../domain/app_settings.dart';
import '../../domain/shared_task_data.dart';
import '../../domain/tab_definition.dart';
import '../../domain/task.dart';
import '../../domain/task_sort.dart';
import '../../providers/calendar_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/sharing_provider.dart';
import '../../providers/task_providers.dart';
import '../../services/url_preview_service.dart';
import '../widgets/filter_sheet.dart';
import '../widgets/grouped_task_list_view.dart';
import '../widgets/task_row_widget.dart';

class TaskListScreen extends ConsumerWidget {
  const TaskListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(settingsProvider).when(
          loading: () => const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Scaffold(
            body: Center(child: Text('Failed to load settings: $e')),
          ),
          data: (settings) => _TaskListScaffold(settings: settings),
        );
  }
}

// ── Scaffold ──────────────────────────────────────────────────────────────────

class _TaskListScaffold extends ConsumerStatefulWidget {
  final AppSettings settings;
  const _TaskListScaffold({required this.settings});

  @override
  ConsumerState<_TaskListScaffold> createState() => _TaskListScaffoldState();
}

class _TaskListScaffoldState extends ConsumerState<_TaskListScaffold> {
  bool _syncing = false;
  bool _searching = false;
  final _searchCtrl = TextEditingController();

  List<TabDefinition> get _tabs => widget.settings.tabs;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openSearch() => setState(() => _searching = true);

  void _closeSearch() {
    setState(() {
      _searching = false;
      _searchCtrl.clear();
    });
    ref.read(activeFilterProvider.notifier).clear();
  }

  void _submitSearch(String value) {
    final q = value.trim();
    if (q.isEmpty) {
      ref.read(activeFilterProvider.notifier).clear();
    } else {
      ref.read(activeFilterProvider.notifier).set('description.contains:$q');
    }
  }

  Future<void> _exportTasks() async {
    try {
      final repo = ref.read(taskRepositoryProvider);
      final json = await repo.exportJson();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => _ExportDialog(json: json),
      );
    } catch (e, st) {
      debugPrint('[WUI] Export failed: $e\n$st');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('Export failed: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ));
    }
  }

  Future<void> _sync() async {
    setState(() => _syncing = true);
    try {
      final repo = ref.read(taskRepositoryProvider);
      final output = await repo.sync(
        server: widget.settings.taskdServer,
        credentials: widget.settings.taskdCredentials,
      );
      ref.invalidate(taskListProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(output.isNotEmpty ? output : 'Sync complete.'),
          duration: const Duration(seconds: 5),
        ));
    } catch (e, st) {
      debugPrint('[WUI] TaskWarrior sync failed: $e\n$st');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('Sync failed: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
          duration: const Duration(seconds: 8),
        ));
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  // Called from ref.listen when a URL is shared into the app.
  Future<void> _processSharedUrl(String url) async {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(const SnackBar(
      content: Row(children: [
        SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2)),
        SizedBox(width: 12),
        Text('Fetching link preview…'),
      ]),
      duration: Duration(seconds: 30),
    ));

    final preview = await UrlPreviewService.fetch(url);
    messenger.hideCurrentSnackBar();
    if (!mounted) return;

    context.pushNamed('taskCreate',
        extra: SharedTaskData(
          description: preview?.title,
          project: preview?.project,
          url: url,
          annotation: 'LINK: $url',
          previewFailed: preview == null,
        ));
  }

  Future<void> _pasteUrl() async {
    String? url;
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text ?? '';
      final match = RegExp(r'https?://\S+').firstMatch(text);
      url = match?.group(0);
    } catch (e, st) {
      debugPrint('[WUI] Clipboard read failed: $e\n$st');
    }

    if (url == null) {
      // Fallback: ask the user to paste manually.
      if (!mounted) return;
      final ctrl = TextEditingController();
      final result = await showDialog<String>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Paste URL'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'https://…'),
            keyboardType: TextInputType.url,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, ctrl.text.trim()),
              child: const Text('Add'),
            ),
          ],
        ),
      );
      ctrl.dispose();
      url = result;
    }

    if (url != null && url.isNotEmpty) {
      ref.read(sharedUrlProvider.notifier).set(url);
    }
  }

  Future<void> _syncCalendar() async {
    try {
      await ref.read(calendarSyncProvider.notifier).sync();
      final result = ref.read(calendarSyncProvider).asData?.value;
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(result != null ? 'Calendar synced. $result' : 'Calendar sync complete.'),
          duration: const Duration(seconds: 5),
        ));
    } catch (e, st) {
      debugPrint('[WUI] Calendar sync failed: $e\n$st');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('Calendar sync failed: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
          duration: const Duration(seconds: 8),
        ));
    }
  }

  @override
  Widget build(BuildContext context) {
    // Handle URL shared via Android share sheet.
    ref.listen<String?>(sharedUrlProvider, (prev, url) {
      if (url == null) return;
      ref.read(sharedUrlProvider.notifier).set(null);
      _processSharedUrl(url).catchError((e, st) {
        debugPrint('[WUI] processSharedUrl failed: $e\n$st');
      });
    });

    final tabs = _tabs;
    final activeFilter = ref.watch(activeFilterProvider);

    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: _searching
              ? TextField(
                  controller: _searchCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'Search descriptions…',
                    border: InputBorder.none,
                  ),
                  onChanged: _submitSearch,
                  onSubmitted: _submitSearch,
                )
              : const Text('WUI'),
          leading: _searching
              ? IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: _closeSearch,
                )
              : null,
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: tabs.map((t) => _CountedTab(tab: t)).toList(),
          ),
          actions: _searching
              ? [
                  if (_searchCtrl.text.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchCtrl.clear();
                        _submitSearch('');
                      },
                    ),
                ]
              : [
                  IconButton(
                    icon: const Icon(Icons.search),
                    tooltip: 'Search',
                    onPressed: _openSearch,
                  ),
                  if (_syncing)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else
                    IconButton(
                      icon: const Icon(Icons.sync),
                      tooltip: 'Sync',
                      onPressed: _sync,
                    ),
                  if (kIsWeb)
                    IconButton(
                      icon: const Icon(Icons.content_paste_outlined),
                      tooltip: 'Paste URL',
                      onPressed: _pasteUrl,
                    ),
                  IconButton(
                    icon: Badge(
                      isLabelVisible: activeFilter != null,
                      child: const Icon(Icons.filter_list),
                    ),
                    tooltip: 'Filter',
                    onPressed: () => showFilterSheet(context, ref),
                  ),
                  if (activeFilter != null)
                    IconButton(
                      icon: const Icon(Icons.filter_list_off),
                      tooltip: 'Clear filter',
                      onPressed: () =>
                          ref.read(activeFilterProvider.notifier).clear(),
                    ),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert),
                    itemBuilder: (_) {
                      final calEnabled = ref
                          .read(settingsProvider)
                          .asData
                          ?.value
                          .calendarEnabled ??
                          false;
                      return [
                        if (calEnabled)
                          const PopupMenuItem(
                            value: 'calendar_sync',
                            child: ListTile(
                              leading: Icon(Icons.calendar_today_outlined),
                              title: Text('Sync calendar'),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        const PopupMenuItem(
                          value: 'export',
                          child: ListTile(
                            leading: Icon(Icons.download_outlined),
                            title: Text('Export tasks'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'settings',
                          child: ListTile(
                            leading: Icon(Icons.settings_outlined),
                            title: Text('Settings'),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ];
                    },
                    onSelected: (v) {
                      if (v == 'calendar_sync') _syncCalendar();
                      if (v == 'export') _exportTasks();
                      if (v == 'settings') context.pushNamed('settings');
                    },
                  ),
                ],
        ),
        body: TabBarView(
          children: tabs.map((tab) => _TaskTabPage(tab: tab)).toList(),
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () => context.pushNamed('taskCreate'),
          tooltip: 'New task',
          child: const Icon(Icons.add),
        ),
      ),
    );
  }
}

// ── Individual tab page ───────────────────────────────────────────────────────

class _TaskTabPage extends ConsumerStatefulWidget {
  final TabDefinition tab;
  const _TaskTabPage({required this.tab});

  @override
  ConsumerState<_TaskTabPage> createState() => _TaskTabPageState();
}

class _TaskTabPageState extends ConsumerState<_TaskTabPage> {
  final Set<String> _selected = {};
  bool _selecting = false;

  void _enterSelectMode(String uuid) {
    setState(() {
      _selecting = true;
      _selected.add(uuid);
    });
  }

  void _exitSelectMode() {
    setState(() {
      _selecting = false;
      _selected.clear();
    });
  }

  void _toggle(String uuid) {
    setState(() {
      if (_selected.contains(uuid)) {
        _selected.remove(uuid);
        if (_selected.isEmpty) _selecting = false;
      } else {
        _selected.add(uuid);
      }
    });
  }

  Future<void> _bulkDone(BuildContext context) async {
    final uuids = List<String>.from(_selected);
    _exitSelectMode();
    final mutations = ref.read(taskMutationsProvider);
    for (final uuid in uuids) {
      await mutations.done(uuid, widget.tab.filter);
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('${uuids.length} task${uuids.length == 1 ? '' : 's'} completed.'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              final mutations = ref.read(taskMutationsProvider);
              for (var i = 0; i < uuids.length; i++) {
                await mutations.undo(widget.tab.filter);
              }
            },
          ),
        ));
    }
  }

  Future<void> _bulkDelete(BuildContext context) async {
    final uuids = List<String>.from(_selected);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Delete ${uuids.length} task${uuids.length == 1 ? '' : 's'}?'),
        content: const Text('This cannot be undone.'),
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
    if (confirmed != true) return;
    _exitSelectMode();
    final mutations = ref.read(taskMutationsProvider);
    for (final uuid in uuids) {
      await mutations.delete(uuid, widget.tab.filter);
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('${uuids.length} task${uuids.length == 1 ? '' : 's'} deleted.'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              for (var i = 0; i < uuids.length; i++) {
                await mutations.undo(widget.tab.filter);
              }
            },
          ),
        ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ref.watch(taskListProvider(widget.tab.filter)).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => _ErrorState(
            message: e.toString(),
            onRetry: () => ref.invalidate(taskListProvider(widget.tab.filter)),
          ),
          data: (rawTasks) {
            final tasks = sortTasks(rawTasks, widget.tab.sort,
                reverse: widget.tab.sortReverse);
            if (widget.tab.isGrouping) {
              return RefreshIndicator(
                onRefresh: () async =>
                    ref.invalidate(taskListProvider(widget.tab.filter)),
                child: GroupedTaskListView(
                  tasks: tasks,
                  groupType: widget.tab.name == 'Projects'
                      ? GroupType.project
                      : GroupType.tag,
                  baseFilter: widget.tab.filter,
                ),
              );
            }
            if (tasks.isEmpty) return _EmptyState(tab: widget.tab);
            return Column(
              children: [
                if (_selecting)
                  Material(
                    color: cs.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: _exitSelectMode,
                            visualDensity: VisualDensity.compact,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${_selected.length} selected',
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: cs.onPrimaryContainer),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            icon: const Icon(Icons.check_circle_outline,
                                size: 18),
                            label: const Text('Done'),
                            onPressed: _selected.isEmpty
                                ? null
                                : () => _bulkDone(context),
                          ),
                          TextButton.icon(
                            icon: Icon(Icons.delete_outline,
                                size: 18, color: cs.error),
                            label: Text('Delete',
                                style: TextStyle(color: cs.error)),
                            onPressed: _selected.isEmpty
                                ? null
                                : () => _bulkDelete(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                Expanded(
                  child: _TaskList(
                    tasks: tasks,
                    tab: widget.tab,
                    selecting: _selecting,
                    selected: _selected,
                    onEnterSelect: _enterSelectMode,
                    onToggle: _toggle,
                  ),
                ),
              ],
            );
          },
        );
  }
}

// ── Task list with pull-to-refresh ────────────────────────────────────────────

class _TaskList extends ConsumerWidget {
  final List<Task> tasks;
  final TabDefinition tab;
  final bool selecting;
  final Set<String> selected;
  final ValueChanged<String> onEnterSelect;
  final ValueChanged<String> onToggle;

  const _TaskList({
    required this.tasks,
    required this.tab,
    required this.selecting,
    required this.selected,
    required this.onEnterSelect,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(taskListProvider(tab.filter)),
      child: ListView.separated(
        itemCount: tasks.length,
        separatorBuilder: (context, _) =>
            Divider(height: 1, color: Theme.of(context).dividerColor),
        itemBuilder: (_, i) {
          final task = tasks[i];
          if (selecting) {
            return CheckboxListTile(
              value: selected.contains(task.uuid),
              onChanged: (_) => onToggle(task.uuid),
              title: Text(task.description,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: task.project != null ? Text(task.project!) : null,
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
            );
          }
          return TaskRowWidget(
            task: task,
            baseFilter: tab.filter,
            onLongPress: () => onEnterSelect(task.uuid),
          );
        },
      ),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final TabDefinition tab;

  const _EmptyState({required this.tab});

  String get _message => switch (tab.name) {
        'Next' => 'No pending tasks.\nTap + to add one.',
        'Waiting' => 'No waiting tasks.',
        'Projects' => 'No projects found.',
        'Tags' => 'No tags found.',
        _ => 'No tasks match this filter.',
      };

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.checklist_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
            const SizedBox(height: 16),
            Text(
              _message,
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

// ── Tab with optional count badge ─────────────────────────────────────────────

class _CountedTab extends ConsumerWidget {
  final TabDefinition tab;
  const _CountedTab({required this.tab});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name =
        tab.name.length > 14 ? '${tab.name.substring(0, 13)}…' : tab.name;
    if (tab.isGrouping) return Tab(text: name);
    final count =
        ref.watch(taskListProvider(tab.filter)).asData?.value.length;
    if (count == null) return Tab(text: name);
    return Tab(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(name),
          const SizedBox(width: 5),
          _CountBadge(count: count),
        ],
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  final int count;
  const _CountBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: cs.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$count',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: cs.onSecondaryContainer,
        ),
      ),
    );
  }
}

// ── Export dialog ─────────────────────────────────────────────────────────────

class _ExportDialog extends StatelessWidget {
  final String json;
  const _ExportDialog({required this.json});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Export tasks'),
      content: SizedBox(
        width: double.maxFinite,
        height: 300,
        child: SingleChildScrollView(
          child: SelectableText(
            json,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: json));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Copied to clipboard')),
            );
          },
          child: const Text('Copy'),
        ),
        TextButton(
          onPressed: () => Share.share(json, subject: 'Taskwarrior export'),
          child: const Text('Share'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

// ── Error state ───────────────────────────────────────────────────────────────

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 48,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
