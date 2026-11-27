import 'package:flutter/material.dart';

/// One choice of an [OptionsCard]: a flight, a hotel, a train...
typedef TravelOption = ({
  String value,
  String title,
  String subtitle,
  String price,
});

/// A card that lists [options] and lets the user pick one.
class OptionsCard extends StatelessWidget {
  const new({
    required this.title,
    required this.options,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final String title;
  final List<TravelOption> options;

  /// The `value` of the chosen option, if any.
  final String? selected;
  final ValueChanged<String>? onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(title, style: theme.textTheme.titleMedium),
            ),
            const SizedBox(height: 4),
            for (final option in options)
              ListTile(
                selected: option.value == selected,
                selectedTileColor: theme.colorScheme.primaryContainer,
                title: Text(option.title),
                subtitle: option.subtitle.isEmpty
                    ? null
                    : Text(option.subtitle),
                leading: Icon(
                  option.value == selected
                      ? Icons.check_circle
                      : Icons.circle_outlined,
                ),
                trailing: Text(option.price, style: theme.textTheme.titleSmall),
                onTap: onSelected == null
                    ? null
                    : () => onSelected!(option.value),
              ),
          ],
        ),
      ),
    );
  }
}
