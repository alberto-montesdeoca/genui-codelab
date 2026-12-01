import 'dart:io';

import 'package:dotenv/dotenv.dart';

/// The variables of the `.env` file at [path], if there is one, plus the
/// process [environment]. The real environment wins over the file, unless
/// the variable is exported empty.
Map<String, String> loadEnvironment({
  String path = '.env',
  Map<String, String>? environment,
}) {
  final file = DotEnv(quiet: true)..load([path]);
  return {
    // `map` is meant for tests, but it is the only way to list the variables.
    // ignore: invalid_use_of_visible_for_testing_member
    ...file.map,
    for (final entry in (environment ?? Platform.environment).entries)
      if (entry.value.isNotEmpty) entry.key: entry.value,
  };
}
