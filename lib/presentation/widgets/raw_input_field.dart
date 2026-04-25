import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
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
  int _prefixEnd = -1;
  bool _isDateField = false;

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

    final projectM = RegExp(r'(?:^|\s)(?:project|pro):(\S*)$').firstMatch(seg);
    final tagM = RegExp(r'(?:^|\s)\+(\S*)$').firstMatch(seg);
    final priorityM =
        RegExp(r'(?:^|\s)(?:priority|pri):(\S*)$').firstMatch(seg);
    final dateM = RegExp(
      r'(?:^|\s)(?:due|scheduled|sch|wait|wai|until|unt):(\S*)$',
    ).firstMatch(seg);

    if (projectM != null) {
      _isDateField = false;
      _suggest(
        cursor: cursor,
        partial: projectM.group(1)!,
        candidates: ref.read(projectsProvider).asData?.value ?? [],
      );
    } else if (tagM != null) {
      _isDateField = false;
      _suggest(
        cursor: cursor,
        partial: tagM.group(1)!,
        candidates: ref.read(tagsProvider).asData?.value ?? [],
      );
    } else if (priorityM != null) {
      _isDateField = false;
      _suggest(
        cursor: cursor,
        partial: priorityM.group(1)!,
        candidates: const ['H', 'M', 'L'],
        caseSensitive: false,
      );
    } else if (dateM != null) {
      _isDateField = true;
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
      _isDateField = false;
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
    if (_suggestions.isNotEmpty || _prefixEnd >= 0 || _isDateField) {
      setState(() {
        _suggestions = [];
        _prefixEnd = -1;
        _isDateField = false;
      });
    }
  }

  void _insert(String suggestion) {
    if (_prefixEnd < 0) return;
    final text = widget.controller.text;
    final cursor = widget.controller.selection.baseOffset;
    if (cursor < 0 || cursor > text.length) return;

    final newText =
        '${text.substring(0, _prefixEnd)}$suggestion ${text.substring(cursor)}';
    widget.controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(
        offset: _prefixEnd + suggestion.length + 1,
      ),
    );
  }

  Future<void> _pickDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 0, minute: 0),
      helpText: 'Set time (cancel for date only)',
    );
    if (!mounted) return;

    final d = pickedDate;
    final String dateStr;
    if (pickedTime != null) {
      dateStr = DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(
        DateTime(d.year, d.month, d.day, pickedTime.hour, pickedTime.minute),
      );
    } else {
      dateStr = DateFormat('yyyy-MM-dd').format(d);
    }
    _insert(dateStr);
  }

  @override
  Widget build(BuildContext context) {
    // Kick off provider loading and re-run text-change logic once data arrives,
    // so suggestions work even if the user types before the providers finish.
    ref.listen(projectsProvider, (prev, next) => _onTextChanged());
    ref.listen(tagsProvider, (prev, next) => _onTextChanged());

    final showBar = _suggestions.isNotEmpty || _isDateField;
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
        if (showBar)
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
              children: [
                if (_isDateField)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      avatar: const Icon(Icons.calendar_today_outlined, size: 14),
                      label: const Text('Pick…', style: TextStyle(fontSize: 12)),
                      onPressed: _pickDate,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ..._suggestions.map((s) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        label: Text(s, style: const TextStyle(fontSize: 12)),
                        onPressed: () => _insert(s),
                        visualDensity: VisualDensity.compact,
                      ),
                    )),
              ],
            ),
          ),
      ],
    );
  }
}
