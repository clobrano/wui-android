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

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(4),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: value?.toLocal() ?? DateTime.now(),
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (picked != null) onChanged(picked.toUtc());
            },
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: label,
                suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              child: Text(
                value != null
                    ? DateFormat('yyyy-MM-dd').format(value!.toLocal())
                    : '',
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
