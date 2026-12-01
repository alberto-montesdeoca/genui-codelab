import 'dart:async';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_flutter/basic_catalog.dart';
import 'package:genui_codelab/travel_booking/design_system/booking_confirmation.dart';
import 'package:genui_codelab/travel_booking/design_system/booking_form.dart';
import 'package:genui_codelab/travel_booking/design_system/date_picker_field.dart';
import 'package:genui_codelab/travel_booking/design_system/options_card.dart';
import 'package:travel_catalog_api/travel_catalog_api.dart';

/// Writes a value to the data path the property `key` is bound to, if any.
void Function(String)? _writer(ComponentProps props, String key) {
  final binding = props.writable(key);
  if (binding == null) return null;
  return (value) {
    try {
      binding.set(value);
    } on A2uiDataError {
      // The data model rejected the edit; the next build shows its value.
    }
  };
}

/// `OptionsCard`: pick one of several options (flights, hotels...).
final optionsCard = ComponentImplementation(
  name: optionsCardApi.name,
  schema: optionsCardApi.schema,
  builder: (context, node, props, buildChild) {
    final write = _writer(props, 'selected');
    final action = props.action('action');
    return OptionsCard(
      title: props.string('title') ?? '',
      options: [
        for (final item in props.list('options'))
          if (item is Map<String, Object?>)
            (
              value: ComponentProps.asString(item['value']) ?? '',
              title: ComponentProps.asString(item['title']) ?? '',
              subtitle: ComponentProps.asString(item['subtitle']) ?? '',
              price: ComponentProps.asString(item['price']) ?? '',
            ),
      ],
      selected: props.string('selected'),
      onSelected: write == null
          ? null
          : (value) {
              write(value);
              if (action != null) unawaited(action());
            },
    );
  },
);

/// `DatePicker`: a date field that opens a calendar.
final datePicker = ComponentImplementation(
  name: datePickerApi.name,
  schema: datePickerApi.schema,
  builder: (context, node, props, buildChild) {
    final write = _writer(props, 'value');
    final action = props.action('action');
    return DatePickerField(
      label: props.string('label') ?? '',
      value: props.string('value') ?? '',
      min: DateTime.tryParse(props.string('min') ?? ''),
      max: DateTime.tryParse(props.string('max') ?? ''),
      onChanged: write == null
          ? null
          : (value) {
              write(value);
              if (action != null) unawaited(action());
            },
    );
  },
);

/// `BookingForm`: passenger details plus a submit button.
final bookingForm = ComponentImplementation(
  name: bookingFormApi.name,
  schema: bookingFormApi.schema,
  builder: (context, node, props, buildChild) {
    final action = props.action('action');
    return BookingForm(
      title: props.string('title') ?? '',
      submitLabel: props.string('submitLabel') ?? 'Submit',
      name: props.string('name') ?? '',
      email: props.string('email') ?? '',
      travelers: props.string('travelers') ?? '1',
      onNameChanged: _writer(props, 'name'),
      onEmailChanged: _writer(props, 'email'),
      onTravelersChanged: _writer(props, 'travelers'),
      onSubmit: action?.call,
    );
  },
);

/// Confirmations that already threw confetti, so a card that scrolls out of
/// the chat and back does not throw it again.
final _celebrated = <String>{};

/// `BookingConfirmation`: the final card, with confetti.
final bookingConfirmation = ComponentImplementation(
  name: bookingConfirmationApi.name,
  schema: bookingConfirmationApi.schema,
  builder: (context, node, props, buildChild) => BookingConfirmation(
    title: props.string('title') ?? '',
    details: [
      for (final line in props.list('details')) ?ComponentProps.asString(line),
    ],
    reference: props.string('reference') ?? '',
    celebrate: _celebrated.add(node.instanceId),
  ),
);

/// The travel booking catalog: the schemas come from `travel_catalog_api`,
/// which the backend shares, and this adds the widgets that render them.
CatalogImplementation travelCatalog() {
  final api = travelCatalogApi();
  return CatalogImplementation(
    id: api.id,
    title: api.title,
    description: api.description,
    protocolVersion: api.protocolVersion,
    instructions: api.instructions,
    components: [
      BasicComponents.column,
      BasicComponents.row,
      BasicComponents.text,
      BasicComponents.button,
      optionsCard,
      datePicker,
      bookingForm,
      bookingConfirmation,
    ],
    functions: BasicCatalog.v1_0().functions.values.toList(),
    definitions: api.definitions,
  );
}
