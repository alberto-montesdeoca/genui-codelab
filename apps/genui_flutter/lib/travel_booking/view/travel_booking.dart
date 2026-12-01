import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:genui_api/genui_api.dart';
import 'package:genui_codelab/a2ui_generator_chat/a2ui_generator_chat.dart';
import 'package:genui_codelab/travel_booking/catalog/travel_catalog.dart';
import 'package:material_ui/material_ui.dart';

/// A chat that manages trip bookings with our own design system.
class TravelBooking extends StatefulWidget {
  const new({required this.client, super.key});

  final AgentClient client;

  @override
  State<TravelBooking> createState() => _TravelBookingState();
}

class _TravelBookingState extends State<TravelBooking> {
  final CatalogImplementation catalog = travelCatalog();

  @override
  Widget build(BuildContext context) {
    return A2UIGeneratorChat(
      client: widget.client,
      agentId: travelAgentId,
      catalog: catalog,
      title: 'Travel booking',
      hint: 'Where do you want to go?',
    );
  }
}
