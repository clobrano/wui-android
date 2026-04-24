import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/autocomplete_provider.dart';
import '../../providers/filter_history_provider.dart';
import '../../providers/task_providers.dart';

/// Shows the filter bottom sheet and returns the applied filter string,
/// or null if the user dismissed without applying.
Future<String?> showFilterSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _FilterSheet(),
  );
}

class _FilterSheet extends ConsumerStatefulWidget {
  const _FilterSheet();

  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _rawController = TextEditingController();

  // Guided filter state
  String? _project;
  final Set<String> _tags = {};
  String? _priority;
  String? _status;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    // Pre-fill raw with current active filter if any
    final current = ref.read(activeFilterProvider);
    if (current != null) _rawController.text = current;
  }

  @override
  void dispose() {
    _tabController.dispose();
    _rawController.dispose();
    super.dispose();
  }

  String _buildGuidedFilter() {
    final parts = <String>[];
    if (_status != null) parts.add('status:$_status');
    if (_project != null && _project!.isNotEmpty) parts.add('project:$_project');
    for (final tag in _tags) parts.add('+$tag');
    if (_priority != null) parts.add('priority:$_priority');
    return parts.join(' ');
  }

  void _apply(BuildContext context) {
    final filter = _tabController.index == 0
        ? _rawController.text.trim()
        : _buildGuidedFilter();

    if (filter.isNotEmpty) {
      ref.read(filterHistoryProvider.notifier).add(filter);
      ref.read(activeFilterProvider.notifier).set(filter);
    } else {
      ref.read(activeFilterProvider.notifier).clear();
    }
    Navigator.pop(context, filter.isEmpty ? null : filter);
  }

  void _clear(BuildContext context) {
    ref.read(activeFilterProvider.notifier).clear();
    Navigator.pop(context, null);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scrollController) => Column(
        children: [
          // Handle
          Container(
            margin: const EdgeInsets.only(top: 8, bottom: 4),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: cs.outlineVariant,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 8, 0),
            child: Row(
              children: [
                Text('Filter tasks',
                    style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                TextButton(
                  onPressed: () => _clear(context),
                  child: const Text('Clear'),
                ),
                FilledButton(
                  onPressed: () => _apply(context),
                  child: const Text('Apply'),
                ),
                const SizedBox(width: 8),
              ],
            ),
          ),
          // Tabs
          TabBar(
            controller: _tabController,
            tabs: const [
              Tab(text: 'Raw'),
              Tab(text: 'Guided'),
            ],
          ),
          // Body
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _RawTab(
                  controller: _rawController,
                  scrollController: scrollController,
                  onApply: () => _apply(context),
                ),
                _GuidedTab(
                  scrollController: scrollController,
                  project: _project,
                  tags: _tags,
                  priority: _priority,
                  status: _status,
                  onProjectChanged: (p) => setState(() => _project = p),
                  onTagToggled: (t) => setState(() {
                    if (_tags.contains(t)) {
                      _tags.remove(t);
                    } else {
                      _tags.add(t);
                    }
                  }),
                  onPriorityChanged: (p) => setState(() => _priority = p),
                  onStatusChanged: (s) => setState(() => _status = s),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Raw tab ───────────────────────────────────────────────────────────────────

class _RawTab extends ConsumerWidget {
  final TextEditingController controller;
  final ScrollController scrollController;
  final VoidCallback onApply;

  const _RawTab({
    required this.controller,
    required this.scrollController,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(filterHistoryProvider).asData?.value ?? [];

    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      children: [
        TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'e.g. project:work +urgent',
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              icon: const Icon(Icons.clear, size: 18),
              onPressed: () => controller.clear(),
            ),
          ),
          onSubmitted: (_) => onApply(),
        ),
        if (history.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Text('Recent',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      )),
              const Spacer(),
              TextButton(
                onPressed: () =>
                    ref.read(filterHistoryProvider.notifier).clear(),
                child: const Text('Clear all'),
              ),
            ],
          ),
          ...history.map((f) => ListTile(
                dense: true,
                leading: const Icon(Icons.history, size: 18),
                title: Text(f, style: const TextStyle(fontFamily: 'monospace')),
                trailing: IconButton(
                  icon: const Icon(Icons.close, size: 16),
                  onPressed: () =>
                      ref.read(filterHistoryProvider.notifier).remove(f),
                ),
                onTap: () => controller.text = f,
              )),
        ],
      ],
    );
  }
}

// ── Guided tab ────────────────────────────────────────────────────────────────

class _GuidedTab extends ConsumerWidget {
  final ScrollController scrollController;
  final String? project;
  final Set<String> tags;
  final String? priority;
  final String? status;
  final ValueChanged<String?> onProjectChanged;
  final ValueChanged<String> onTagToggled;
  final ValueChanged<String?> onPriorityChanged;
  final ValueChanged<String?> onStatusChanged;

  const _GuidedTab({
    required this.scrollController,
    required this.project,
    required this.tags,
    required this.priority,
    required this.status,
    required this.onProjectChanged,
    required this.onTagToggled,
    required this.onPriorityChanged,
    required this.onStatusChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(projectsProvider).asData?.value ?? [];
    final allTags = ref.watch(tagsProvider).asData?.value ?? [];
    final cs = Theme.of(context).colorScheme;

    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        // Status
        _SectionLabel('Status'),
        Wrap(
          spacing: 8,
          children: ['pending', 'waiting', 'completed', 'deleted'].map((s) {
            final selected = status == s;
            return ChoiceChip(
              label: Text(s),
              selected: selected,
              onSelected: (_) => onStatusChanged(selected ? null : s),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),

        // Project
        _SectionLabel('Project'),
        if (projects.isEmpty)
          Text('No projects found.',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13))
        else
          DropdownButtonFormField<String>(
            value: project,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              isDense: true,
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            hint: const Text('Any project'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Any')),
              ...projects.map((p) => DropdownMenuItem(value: p, child: Text(p))),
            ],
            onChanged: onProjectChanged,
          ),
        const SizedBox(height: 16),

        // Tags
        _SectionLabel('Tags'),
        if (allTags.isEmpty)
          Text('No tags found.',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13))
        else
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: allTags.map((t) {
              final selected = tags.contains(t);
              return FilterChip(
                label: Text('+$t'),
                selected: selected,
                onSelected: (_) => onTagToggled(t),
              );
            }).toList(),
          ),
        const SizedBox(height: 16),

        // Priority
        _SectionLabel('Priority'),
        Wrap(
          spacing: 8,
          children: [
            ('H', 'High'),
            ('M', 'Medium'),
            ('L', 'Low'),
          ].map((p) {
            final selected = priority == p.$1;
            return ChoiceChip(
              label: Text(p.$2),
              selected: selected,
              onSelected: (_) => onPriorityChanged(selected ? null : p.$1),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      );
}
