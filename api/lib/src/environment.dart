import 'dart:io';

import 'package:dotenv/dotenv.dart';

/// The variables of the `.env` file at [path], if there is one, plus the
/// process [environment]. The real environment wins over the file.
DotEnv loadEnvironment({
  String path = '.env',
  Map<String, String>? environment,
}) {
  return DotEnv(quiet: true)
    ..load([path])
    ..addAll(environment ?? Platform.environment);
}
