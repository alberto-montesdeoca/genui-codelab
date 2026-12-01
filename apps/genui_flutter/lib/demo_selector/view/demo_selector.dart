import 'package:genui_codelab/a2ui_generator_canvass/a2ui_generator_canvass.dart';
import 'package:genui_codelab/a2ui_generator_chat/a2ui_generator_chat.dart';
import 'package:genui_codelab/gemini/gemini_generate.dart';
import 'package:genui_codelab/hello_a2ui/hello_a2ui.dart';
import 'package:genui_codelab/travel_booking/travel_booking.dart';
import 'package:material_ui/material_ui.dart';

class DemoSelector extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('A2UI demos')),
      body: ListView(
        children: [
          _DemoTile(
            title: 'Hello A2UI',
            subtitle: 'A hand-written surface: a form rendered from messages',
            icon: Icons.description_outlined,
            builder: (_) => const HelloA2ui(),
          ),
          _DemoTile(
            title: 'Generator: canvas',
            subtitle: 'Gemini builds one UI from a prompt, streamed',
            icon: Icons.brush_outlined,
            builder: (_) =>
                const A2UIGeneratorCanvass(generate: geminiGenerate),
          ),
          _DemoTile(
            title: 'Generator: chat',
            subtitle: 'Gemini answers each message with new UI',
            icon: Icons.chat_bubble_outline,
            builder: (_) =>
                const A2UIGeneratorChat(generate: geminiGenerateChat),
          ),
          _DemoTile(
            title: 'Travel booking',
            subtitle: 'A booking chat built with our own design system',
            icon: Icons.flight_takeoff,
            builder: (_) => const TravelBooking(generate: geminiGenerateChat),
          ),
        ],
      ),
    );
  }
}

class _DemoTile extends StatelessWidget {
  const new({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.builder,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () =>
          Navigator.of(context).push(MaterialPageRoute<void>(builder: builder)),
    );
  }
}
