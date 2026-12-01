import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:genui_codelab/a2ui_generator_chat/a2ui_generator_chat.dart';
import 'package:genui_codelab/travel_booking/catalog/travel_catalog.dart';
import 'package:material_ui/material_ui.dart';

/// A chat that manages trip bookings with our own design system.
class TravelBooking extends StatefulWidget {
  const new({required this.generate, super.key});

  final GenerateChat generate;

  @override
  State<TravelBooking> createState() => _TravelBookingState();
}

class _TravelBookingState extends State<TravelBooking> {
  final CatalogImplementation catalog = travelCatalog();

  @override
  Widget build(BuildContext context) {
    return A2UIGeneratorChat(
      generate: widget.generate,
      catalog: catalog,
      title: 'Travel booking',
      hint: 'Where do you want to go?',
      role:
          'You are a travel booking assistant. Guide the user one step at '
          'a time: destination, dates, passenger details, confirmation. '
          'Each answer is one short sentence plus the UI of ONLY the next '
          'step, then you wait. Every answer builds new surfaces with new '
          'ids. When you receive a user action, carry on from its data and '
          'show the next step, repeating what was already chosen in text.',
    );
  }
}
