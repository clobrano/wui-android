import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/autocomplete_provider.dart';
import '../../theme.dart';

class RawInputField extends ConsumerStatefulWidget {
  final TextEditingController controller;
  final String? hintText;

  const RawInputField({
    super.key,
    required this.controller,
    this.hintText,
  });

  @override
  ConsumerState<RawInputField> createState() => _RawInputFieldState();
}

class _RawInputFieldState extends ConsumerState<RawInputField> {
  List<String> _suggestions = [];
  int _prefixEnd = -1; // text offset where the partial token starts (after prefix)

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    final text = widget.controller.text;
    final cursor = widget.controller.selection.baseOffset;
    if (cursor < 0 || cursor > text.length) {
      _clear();
      return;
    }
    final seg = text.substring(0, cursor);

    final projectM = RegExp(r'(?:^|\s)project:(\S*)$').firstMatch(seg);
    final tagM = RegExp(r'(?:^|\s)\+(\S*)$').firstMatch(seg);
    final priorityM = RegExp(r'(?:^|\s)priority:(\S*)$').firstMatch(seg);
    final dateM = RegExp(
      r'(?:^|\s)(?:due|scheduled|wait|until):(\S*)$',
    ).firstMatch(seg);

    if (projectM != null) {
      _suggest(
        cursor: cursor,
        partial: projectM.group(1)!,
        candidates: ref.read(projectsProvider).asData?.value ?? [],
      );
    } else if (tagM != null) {
      _suggest(
        cursor: cursor,
        partial: tagM.group(1)!,
        candidates: ref.read(tagsProvider).asData?.value ?? [],
      );
    } else if (priorityM != null) {
      _suggest(
        cursor: cursor,
        partial: priorityM.group(1)!,
        candidates: const ['H', 'M', 'L'],
        caseSensitive: false,
      );
    } else if (dateM != null) {
      const dates = [
        'today', 'tomorrow', 'yesterday',
        'monday', 'tuesday', 'wednesday', 'thursday', 'friday',
        'eow', 'eom', 'eoy',
      ];
      _suggest(
        cursor: cursor,
        partial: dateM.group(1)!,
        candidates: dates,
      );
    } else {
      _clear();
    }
  }

  void _suggest({
    required int cursor,
    required String partial,
    required List<String> candidates,
    bool caseSensitive = true,
  }) {
    final lp = caseSensitive ? partial : partial.toLowerCase();
    final filtered = candidates
        .where((c) => (caseSensitive ? c : c.toLowerCase()).startsWith(lp))
        .take(10)
        .toList();
    setState(() {
      _suggestions = filtered;
      _prefixEnd = cursor - partial.length;
    });
  }

  void _clear() {
    if (_suggestions.isNotEmpty || _prefixEnd >= 0) {
      setState(() {
        _suggestions = [];
        _prefixEnd = -1;
      });
    }
  }

  void _insert(String suggestion) {
    if (_prefixEnd < 0) return;
    final text = widget.controller.text;
    final cursor = widget.controller.selection.baseOffset;
    if (cursor < 0 || cursor > text.length) return;

    final newText =
        text.substring(0, _prefixEnd) + suggestion + ' ' + text.substring(cursor);
    widget.controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(
        offset: _prefixEnd + suggestion.length + 1,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: TextField(
            controller: widget.controller,
            autofocus: true,
            maxLines: null,
            expands: true,
            textAlignVertical: TextAlignVertical.top,
            style: monoStyle.copyWith(fontSize: 14),
            decoration: InputDecoration(
              hintText: widget.hintText ??
                  'e.g. Buy milk due:tomorrow +shopping priority:H',
              contentPadding: const EdgeInsets.all(16),
              border: InputBorder.none,
            ),
          ),
        ),
        if (_suggestions.isNotEmpty)
          Container(
            height: 44,
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: Theme.of(context).dividerColor),
              ),
            ),
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              children: _suggestions
                  .map((s) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ActionChip(
                          label: Text(s, style: const TextStyle(fontSize: 12)),
                          onPressed: () => _insert(s),
                          visualDensity: VisualDensity.compact,
                        ),
                      ))
                  .toList(),
            ),
          ),
      ],
    );
  }
}
