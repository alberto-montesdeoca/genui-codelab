import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';

/// The card shown when a booking is done. It throws confetti once, when it
/// first appears, if [celebrate] is true.
class BookingConfirmation extends StatefulWidget {
  const new({
    required this.title,
    required this.details,
    required this.reference,
    required this.celebrate,
    super.key,
  });

  final String title;
  final List<String> details;
  final String reference;

  /// Whether to throw confetti. Only read when the card first appears.
  final bool celebrate;

  @override
  State<BookingConfirmation> createState() => _BookingConfirmationState();
}

class _BookingConfirmationState extends State<BookingConfirmation> {
  final _confetti = ConfettiController(duration: const Duration(seconds: 3));

  @override
  void initState() {
    super.initState();
    if (widget.celebrate) _confetti.play();
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.check_circle, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.title,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                for (final line in widget.details) Text(line),
                if (widget.reference.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Reference: ${widget.reference}',
                    style: theme.textTheme.labelLarge,
                  ),
                ],
              ],
            ),
          ),
        ),
        ConfettiWidget(
          confettiController: _confetti,
          blastDirection: pi / 2,
          blastDirectionality: BlastDirectionality.explosive,
          numberOfParticles: 20,
        ),
      ],
    );
  }
}
