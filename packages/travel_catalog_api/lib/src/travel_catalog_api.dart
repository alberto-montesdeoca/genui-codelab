import 'package:a2ui_core/a2ui_core.dart';
import 'package:json_schema_builder/json_schema_builder.dart';

/// The id of the travel booking catalog.
///
/// The client and the server both import it, so they cannot disagree on it.
const travelCatalogId = 'travel-booking/v1';

const _dynamicString = r'common_types.json#/$defs/DynamicString';

/// `OptionsCard`: pick one of several options (flights, hotels...).
final optionsCardApi = ComponentApi(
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
);

/// `DatePicker`: a date field that opens a calendar.
final datePickerApi = ComponentApi(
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
);

/// `BookingForm`: passenger details plus a submit button.
final bookingFormApi = ComponentApi(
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
);

/// `BookingConfirmation`: the final card, with confetti.
final bookingConfirmationApi = ComponentApi(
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
);

/// Design guidelines the agent adds to its prompt for this catalog.
const travelCatalogInstructions = '''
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

/// The travel booking catalog without widgets: the schemas of our own
/// components plus `Column`, `Row`, `Text` and `Button` from the basic
/// catalog.
Catalog<ComponentApi, FunctionApi> travelCatalogApi() {
  final basic = BasicCatalog.v1_0();
  return Catalog<ComponentApi, FunctionApi>(
    id: travelCatalogId,
    title: 'Travel booking',
    description: 'Design system for booking trips.',
    protocolVersion: A2uiProtocolVersion.v1_0,
    instructions: travelCatalogInstructions,
    components: [
      for (final name in const ['Column', 'Row', 'Text', 'Button'])
        basic.components[name]!,
      optionsCardApi,
      datePickerApi,
      bookingFormApi,
      bookingConfirmationApi,
    ],
    functions: basic.functions.values.toList(),
    definitions: basic.definitions,
  );
}
