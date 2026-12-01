import 'package:a2ui_core/a2ui_core.dart';
import 'package:json_schema_builder/json_schema_builder.dart';

/// The id of the travel booking catalog.
///
/// The client and the server both import it, so they cannot disagree on it.
const travelCatalogId = 'travel-booking/v1';

/// What differs between the schemas of v1.0 and v0.9: how a binding is
/// written, where the shared types live, and how a component is assembled.
/// Everything else is written once, below.
enum _Dialect {
  v1_0(A2uiProtocolVersion.v1_0, '@path', 'common_types.json'),
  v0_9(
    A2uiProtocolVersion.v0_9,
    'path',
    'https://a2ui.org/specification/v0_9/common_types.json',
  );

  new(this.protocol, this.binding, this._commonTypes);

  static _Dialect of(A2uiProtocolVersion protocol) => switch (protocol) {
    A2uiProtocolVersion.v1_0 => v1_0,
    A2uiProtocolVersion.v0_9 => v0_9,
    A2uiProtocolVersion.v0_9_1 => throw ArgumentError.value(
      protocol,
      'protocol',
      'Use v0_9: v0.9.1 shares its schemas.',
    ),
  };

  final A2uiProtocolVersion protocol;

  /// The key of a data binding: `{"@path": "/a"}` or `{"path": "/a"}`.
  final String binding;

  final String _commonTypes;

  Map<String, Object?> get dynamicString => {
    r'$ref': '$_commonTypes#/\$defs/DynamicString',
  };

  Map<String, Object?> get action => {r'$ref': '$_commonTypes#/\$defs/Action'};

  /// A component of this catalog: [properties] and [required] are its own.
  Schema component(
    String name, {
    required Map<String, Object?> properties,
    required List<String> required,
  }) {
    final own = {
      'component': {'const': name},
      ...properties,
    };
    if (protocol == A2uiProtocolVersion.v1_0) {
      return Schema.fromMap({
        'type': 'object',
        'properties': {
          ...own,
          'weight': {
            'type': 'number',
            'description': 'Flex weight inside a Row or Column.',
            'catalogDefRef': r'#/$defs/Weight',
          },
        },
        'required': ['component', ...required],
      });
    }
    // v0.9 takes `weight` from the catalog's shared definition.
    return Schema.fromMap({
      'type': 'object',
      'allOf': [
        {r'$ref': '$_commonTypes#/\$defs/ComponentCommon'},
        {r'$ref': r'#/$defs/CatalogComponentCommon'},
        {
          'type': 'object',
          'properties': own,
          'required': ['component', ...required],
        },
      ],
      'unevaluatedProperties': false,
    });
  }
}

ComponentApi _optionsCard(_Dialect d) => ComponentApi(
  name: 'OptionsCard',
  schema: d.component(
    'OptionsCard',
    properties: {
      'title': {
        ...d.dynamicString,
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
        ...d.dynamicString,
        'description':
            'Bind it to a data path, e.g. {"${d.binding}": '
            '"/booking/flight"}. Holds the `value` of the chosen option '
            '(empty string until the user picks one).',
      },
      'action': {
        ...d.action,
        'description':
            'Optional. Dispatched right after the user picks, '
            'so the agent learns the choice. Put the chosen path in the '
            'event context.',
      },
    },
    required: ['title', 'options', 'selected'],
  ),
);

ComponentApi _datePicker(_Dialect d) => ComponentApi(
  name: 'DatePicker',
  schema: d.component(
    'DatePicker',
    properties: {
      'label': {...d.dynamicString, 'description': 'e.g. "Departure date".'},
      'value': {
        ...d.dynamicString,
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
        ...d.action,
        'description':
            'Optional. Dispatched right after the user picks, '
            'so the agent learns the choice. Put the chosen path in the '
            'event context.',
      },
    },
    required: ['label', 'value'],
  ),
);

ComponentApi _bookingForm(_Dialect d) => ComponentApi(
  name: 'BookingForm',
  schema: d.component(
    'BookingForm',
    properties: {
      'title': {...d.dynamicString, 'description': 'Heading.'},
      'submitLabel': {
        ...d.dynamicString,
        'description': 'Text of the submit button, e.g. "Book now".',
      },
      'name': {
        ...d.dynamicString,
        'description': 'Bind to a path, e.g. /booking/name. Passenger name.',
      },
      'email': {
        ...d.dynamicString,
        'description': 'Bind to a path, e.g. /booking/email.',
      },
      'travelers': {
        ...d.dynamicString,
        'description':
            'Bind to a path, e.g. /booking/travelers. Number of '
            'travelers, as text; initialize with "1".',
      },
      'action': d.action,
    },
    required: ['title', 'submitLabel', 'name', 'email', 'travelers', 'action'],
  ),
);

ComponentApi _bookingConfirmation(_Dialect d) => ComponentApi(
  name: 'BookingConfirmation',
  schema: d.component(
    'BookingConfirmation',
    properties: {
      'title': {
        ...d.dynamicString,
        'description': 'e.g. "Your trip is booked!".',
      },
      'details': {
        'type': 'array',
        'description': 'Summary lines: destination, dates, passenger...',
        'items': {'type': 'string'},
      },
      'reference': {
        ...d.dynamicString,
        'description': 'An invented booking reference, e.g. "TRV-48213".',
      },
    },
    required: ['title', 'details'],
  ),
);

/// `OptionsCard`: pick one of several options (flights, hotels...), in v1.0.
final ComponentApi optionsCardApi = _optionsCard(_Dialect.v1_0);

/// `DatePicker`: a date field that opens a calendar, in v1.0.
final ComponentApi datePickerApi = _datePicker(_Dialect.v1_0);

/// `BookingForm`: passenger details plus a submit button, in v1.0.
final ComponentApi bookingFormApi = _bookingForm(_Dialect.v1_0);

/// `BookingConfirmation`: the final card, with confetti, in v1.0.
final ComponentApi bookingConfirmationApi = _bookingConfirmation(_Dialect.v1_0);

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
///
/// [protocol] is [A2uiProtocolVersion.v1_0] or [A2uiProtocolVersion.v0_9].
/// Both versions have the same id and component names; only the wording of
/// the schemas and the basic components differ.
Catalog<ComponentApi, FunctionApi> travelCatalogApi({
  A2uiProtocolVersion protocol = A2uiProtocolVersion.v1_0,
}) {
  final d = _Dialect.of(protocol);
  final basic = d.protocol == A2uiProtocolVersion.v1_0
      ? BasicCatalog.v1_0()
      : BasicCatalog.v0_9();
  return Catalog<ComponentApi, FunctionApi>(
    id: travelCatalogId,
    title: 'Travel booking',
    description: 'Design system for booking trips.',
    protocolVersion: d.protocol,
    instructions: travelCatalogInstructions,
    components: [
      for (final name in const ['Column', 'Row', 'Text', 'Button'])
        basic.components[name]!,
      _optionsCard(d),
      _datePicker(d),
      _bookingForm(d),
      _bookingConfirmation(d),
    ],
    functions: basic.functions.values.toList(),
    definitions: basic.definitions,
  );
}
