import 'package:dart_frog/dart_frog.dart';

const _corsHeaders = <String, Object>{
  'access-control-allow-origin': '*',
  'access-control-allow-methods': 'GET, POST, DELETE, OPTIONS',
  'access-control-allow-headers': 'content-type',
};

/// Lets a browser app on another origin call the API, and answers its
/// preflight requests.
Middleware cors() {
  return (handler) {
    return (context) async {
      if (context.request.method == HttpMethod.options) {
        return Response(statusCode: 204, headers: _corsHeaders);
      }
      final response = await handler(context);
      return response.copyWith(headers: _corsHeaders);
    };
  };
}
