import 'package:flutter/material.dart';

/// A read-only field that opens a date picker. [value] is `YYYY-MM-DD`.
class DatePickerField extends StatelessWidget {
  const new({
    required this.label,
    required this.value,
    required this.onChanged,
    this.min,
    this.max,
    super.key,
  });

  final String label;
  final String value;
  final DateTime? min;
  final DateTime? max;
  final ValueChanged<String>? onChanged;

  static String format(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Future<void> _pick(BuildContext context) async {
    final today = DateTime.now();
    final first = min ?? DateTime(today.year - 1);
    final last = max ?? DateTime(today.year + 3);
    var initial = DateTime.tryParse(value) ?? today;
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (picked != null) onChanged?.call(format(picked));
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onChanged == null ? null : () => _pick(context),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          suffixIcon: const Icon(Icons.calendar_today),
        ),
        child: Text(value.isEmpty ? 'Select a date' : value),
      ),
    );
  }
}
