import 'package:fetch_client/fetch_client.dart';
import 'package:http/http.dart' as http;

// `BrowserClient` uses XHR, which waits for the whole response; fetch streams.
http.Client createHttpClient() => FetchClient(mode: RequestMode.cors);
