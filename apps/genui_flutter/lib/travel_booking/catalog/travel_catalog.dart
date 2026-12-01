import 'dart:async';

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_flutter/basic_catalog.dart';
import 'package:genui_codelab/travel_booking/design_system/booking_confirmation.dart';
import 'package:genui_codelab/travel_booking/design_system/booking_form.dart';
import 'package:genui_codelab/travel_booking/design_system/date_picker_field.dart';
import 'package:genui_codelab/travel_booking/design_system/options_card.dart';
import 'package:json_schema_builder/json_schema_builder.dart';

const _dynamicString = r'common_types.json#/$defs/DynamicString';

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
  name: 'OptionsCard',
  schema: Schema.fromMap(const {
    'type': 'object',
    'properties': {
      'component': {'const': 'OptionsCard'},
      'title': {
        r'$ref': _dynamicString,
        'description': 'Heading of the card, e.g. "Flights to Lisbon".',
      },
      'options': {
        'type': 'array',
        'minItems': 1,
        'description': 'The options the user can choose from.',
        'items': {
          'type': 'object',
          'properties': {
            'value': {
              'type': 'string',
              'description':
                  'Unique id of the option; it is what gets '
                  'written to `selected` when the user picks it.',
            },
            'title': {'type': 'string', 'description': 'Main line.'},
            'subtitle': {
              'type': 'string',
              'description': 'Secondary line, e.g. times or amenities.',
            },
            'price': {'type': 'string', 'description': 'e.g. "120 EUR".'},
          },
          'required': ['value', 'title', 'price'],
          'additionalProperties': false,
        },
      },
      'selected': {
        r'$ref': _dynamicString,
        'description':
            'Bind it to a data path, e.g. {"@path": '
            '"/booking/flight"}. Holds the `value` of the chosen option '
            '(empty string until the user picks one).',
      },
      'action': {
        r'$ref': r'common_types.json#/$defs/Action',
        'description':
            'Optional. Dispatched right after the user picks, '
            'so the agent learns the choice. Put the chosen path in the '
            'event context.',
      },
      'weight': {
        'type': 'number',
        'description': 'Flex weight inside a Row or Column.',
        'catalogDefRef': r'#/$defs/Weight',
      },
    },
    'required': ['component', 'title', 'options', 'selected'],
  }),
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
  name: 'DatePicker',
  schema: Schema.fromMap(const {
    'type': 'object',
    'properties': {
      'component': {'const': 'DatePicker'},
      'label': {
        r'$ref': _dynamicString,
        'description': 'e.g. "Departure date".',
      },
      'value': {
        r'$ref': _dynamicString,
        'description':
            'Bind it to a data path. Holds the picked date as '
            'YYYY-MM-DD (empty string until picked).',
      },
      'min': {
        'type': 'string',
        'format': 'date',
        'description': 'Earliest selectable date, YYYY-MM-DD.',
      },
      'max': {
        'type': 'string',
        'format': 'date',
        'description': 'Latest selectable date, YYYY-MM-DD.',
      },
      'action': {
        r'$ref': r'common_types.json#/$defs/Action',
        'description':
            'Optional. Dispatched right after the user picks, '
            'so the agent learns the choice. Put the chosen path in the '
            'event context.',
      },
      'weight': {
        'type': 'number',
        'description': 'Flex weight inside a Row or Column.',
        'catalogDefRef': r'#/$defs/Weight',
      },
    },
    'required': ['component', 'label', 'value'],
  }),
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
  name: 'BookingForm',
  schema: Schema.fromMap(const {
    'type': 'object',
    'properties': {
      'component': {'const': 'BookingForm'},
      'title': {r'$ref': _dynamicString, 'description': 'Heading.'},
      'submitLabel': {
        r'$ref': _dynamicString,
        'description': 'Text of the submit button, e.g. "Book now".',
      },
      'name': {
        r'$ref': _dynamicString,
        'description': 'Bind to a path, e.g. /booking/name. Passenger name.',
      },
      'email': {
        r'$ref': _dynamicString,
        'description': 'Bind to a path, e.g. /booking/email.',
      },
      'travelers': {
        r'$ref': _dynamicString,
        'description':
            'Bind to a path, e.g. /booking/travelers. Number of '
            'travelers, as text; initialize with "1".',
      },
      'action': {r'$ref': r'common_types.json#/$defs/Action'},
      'weight': {
        'type': 'number',
        'description': 'Flex weight inside a Row or Column.',
        'catalogDefRef': r'#/$defs/Weight',
      },
    },
    'required': [
      'component',
      'title',
      'submitLabel',
      'name',
      'email',
      'travelers',
      'action',
    ],
  }),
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
  name: 'BookingConfirmation',
  schema: Schema.fromMap(const {
    'type': 'object',
    'properties': {
      'component': {'const': 'BookingConfirmation'},
      'title': {
        r'$ref': _dynamicString,
        'description': 'e.g. "Your trip is booked!".',
      },
      'details': {
        'type': 'array',
        'description': 'Summary lines: destination, dates, passenger...',
        'items': {'type': 'string'},
      },
      'reference': {
        r'$ref': _dynamicString,
        'description': 'An invented booking reference, e.g. "TRV-48213".',
      },
      'weight': {
        'type': 'number',
        'description': 'Flex weight inside a Row or Column.',
        'catalogDefRef': r'#/$defs/Weight',
      },
    },
    'required': ['component', 'title', 'details'],
  }),
  builder: (context, node, props, buildChild) => BookingConfirmation(
    title: props.string('title') ?? '',
    details: [
      for (final line in props.list('details')) ?ComponentProps.asString(line),
    ],
    reference: props.string('reference') ?? '',
    celebrate: _celebrated.add(node.instanceId),
  ),
);

const _instructions = '''
You are building trip booking screens. Use ONLY these components.
- Layout and copy: Column, Row, Text, Button (basic components).
- OptionsCard: show choices (flights, hotels) and bind `selected` to a data
  path. Initialize that path with "" via updateDataModel. Give it an
  `action` whose event context holds the selected path.
- DatePicker: one date, bound to a data path, with an `action` whose event
  context holds that path.
- BookingForm: passenger details. Its `action` is dispatched on submit; put
  the paths of name, email and travelers in the event context.
- BookingConfirmation: ONLY in the last step, after the user submitted the
  passenger details. It throws confetti, so use it once, never earlier.
Build ONE step per answer and wait for the user's action before the next:
destination, then dates, then passenger details, then a confirmation.
Never show the next step before the user has completed the current one.
Property values must match their schema exactly: `weight` is only a number
(never "bold"), and Text has no style other than `variant`.
Always initialize every bound path with updateDataModel before the
components. Offer 3 options per card, with realistic invented prices.
''';

/// The travel booking catalog: our own design system (`OptionsCard`,
/// `BookingForm`, `DatePicker`) plus the basic layout components.
CatalogImplementation travelCatalog() => CatalogImplementation(
  id: 'travel-booking/v1',
  title: 'Travel booking',
  description: 'Design system for booking trips.',
  protocolVersion: A2uiProtocolVersion.v1_0,
  instructions: _instructions,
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
  definitions: BasicComponents.api.definitions,
);
