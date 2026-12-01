import 'dart:io';

import 'package:api/api.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../routes/_middleware.dart' as root_middleware;
import 'route_helpers.dart';

void main() {
  RequestContext contextFor(HttpMethod method) {
    final context = MockRequestContext();
    final request = MockRequest();
    when(() => request.method).thenReturn(method);
    when(() => context.request).thenReturn(request);
    return context;
  }

  test('answers a preflight request without calling the route', () async {
    var called = false;
    final handler = cors()((context) {
      called = true;
      return Response();
    });
    final response = await handler(contextFor(HttpMethod.options));
    expect(response.statusCode, equals(HttpStatus.noContent));
    expect(response.headers['access-control-allow-origin'], equals('*'));
    expect(
      response.headers['access-control-allow-headers'],
      equals('content-type'),
    );
    expect(called, isFalse);
  });

  test('keeps the headers the route set', () async {
    final handler = cors()((context) => Response(headers: {'x-route': 'kept'}));
    final response = await handler(contextFor(HttpMethod.post));
    expect(response.headers['x-route'], equals('kept'));
  });

  test('is applied to every route by the root middleware', () async {
    final handler = root_middleware.middleware((context) => Response());
    final response = await handler(contextFor(HttpMethod.options));
    expect(response.statusCode, equals(HttpStatus.noContent));
    expect(response.headers['access-control-allow-origin'], equals('*'));
  });

  test('adds the CORS headers to the response of a route', () async {
    final handler = cors()((context) => Response(body: 'ok'));
    final response = await handler(contextFor(HttpMethod.post));
    expect(await response.body(), equals('ok'));
    expect(response.headers['access-control-allow-origin'], equals('*'));
    expect(response.headers['access-control-allow-methods'], contains('POST'));
  });
}
