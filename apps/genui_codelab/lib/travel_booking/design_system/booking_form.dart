import 'package:flutter/material.dart';

/// The passenger form of a booking: name, email and number of travelers.
class BookingForm extends StatefulWidget {
  const new({
    required this.title,
    required this.submitLabel,
    required this.name,
    required this.email,
    required this.travelers,
    required this.onNameChanged,
    required this.onEmailChanged,
    required this.onTravelersChanged,
    required this.onSubmit,
    super.key,
  });

  final String title;
  final String submitLabel;
  final String name;
  final String email;
  final String travelers;
  final ValueChanged<String>? onNameChanged;
  final ValueChanged<String>? onEmailChanged;
  final ValueChanged<String>? onTravelersChanged;
  final VoidCallback? onSubmit;

  @override
  State<BookingForm> createState() => _BookingFormState();
}

class _BookingFormState extends State<BookingForm> {
  late final _name = TextEditingController(text: widget.name);
  late final _email = TextEditingController(text: widget.email);
  late final _travelers = TextEditingController(text: widget.travelers);

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _travelers.dispose();
    super.dispose();
  }

  bool get _valid =>
      _name.text.trim().isNotEmpty &&
      _email.text.contains('@') &&
      (int.tryParse(_travelers.text) ?? 0) > 0;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Full name',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) {
                widget.onNameChanged?.call(v);
                setState(() {});
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) {
                widget.onEmailChanged?.call(v);
                setState(() {});
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _travelers,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Travelers',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) {
                widget.onTravelersChanged?.call(v);
                setState(() {});
              },
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _valid ? widget.onSubmit : null,
              child: Text(widget.submitLabel),
            ),
          ],
        ),
      ),
    );
  }
}
