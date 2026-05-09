import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class DateFieldWidget extends StatelessWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  const DateFieldWidget({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  bool get _hasTime {
    if (value == null) return false;
    final local = value!.toLocal();
    return local.hour != 0 || local.minute != 0;
  }

  String get _displayText {
    if (value == null) return '';
    return _hasTime
        ? DateFormat('yyyy-MM-dd HH:mm').format(value!.toLocal())
        : DateFormat('yyyy-MM-dd').format(value!.toLocal());
  }

  Future<void> _pick(BuildContext context) async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: value?.toLocal() ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (pickedDate == null) return;
    if (!context.mounted) return;

    // Pre-fill time picker with existing time, or default to current time so
    // that tapping OK without changing gives a sensible non-midnight value.
    final initialTime = _hasTime
        ? TimeOfDay.fromDateTime(value!.toLocal())
        : TimeOfDay.now();

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: initialTime,
      helpText: 'Set time (cancel for date only)',
    );
    if (!context.mounted) return;

    final d = pickedDate;
    if (pickedTime != null) {
      onChanged(DateTime(
        d.year, d.month, d.day,
        pickedTime.hour, pickedTime.minute,
      ).toUtc());
    } else {
      // Cancelled time picker → date only (midnight local → UTC).
      onChanged(DateTime(d.year, d.month, d.day).toUtc());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(4),
            onTap: () => _pick(context),
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: label,
                suffixIcon: Icon(
                  _hasTime ? Icons.access_time_outlined : Icons.calendar_today_outlined,
                  size: 18,
                ),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              child: Text(
                _displayText,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ),
        ),
        if (value != null)
          IconButton(
            icon: const Icon(Icons.clear, size: 18),
            tooltip: 'Clear $label',
            onPressed: () => onChanged(null),
          ),
      ],
    );
  }
}
