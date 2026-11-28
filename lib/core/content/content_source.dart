import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Where a content file can come from.
///
/// Deliberately tiny (`Future<String?> fetch(fileName)`) so tests can fake it and
/// so swapping hosting providers later touches one class.
abstract class ContentSource {
  /// Returns the file's text, or `null` when it does not exist. Throws on
  /// network errors — callers treat that as "use the bundled copy".
  Future<String?> fetch(String fileName);
}

/// Reads only from the app bundle. Returns `null` for every fetch, which is the
/// "offline, bundled content is enough" default.
class BundledContentSource implements ContentSource {
  const BundledContentSource();

  @override
  Future<String?> fetch(String fileName) async => null;
}

/// Reads from static hosting with a hard timeout.
///
/// Uses `dart:io`'s [HttpClient] on purpose: no extra package, no plugin, and a
/// children's app should not open a socket it does not need. (A web build would
/// need `package:http`; MindRace ships on Android.)
class HttpContentSource implements ContentSource {
  HttpContentSource({
    required this.baseUrl,
    this.timeout = const Duration(seconds: 3),
    HttpClient? client,
  }) : _client = client ?? HttpClient();

  final String baseUrl;
  final Duration timeout;
  final HttpClient _client;

  @override
  Future<String?> fetch(String fileName) async {
    if (baseUrl.isEmpty) return null;

    final Uri uri = Uri.parse(
      baseUrl.endsWith('/') ? '$baseUrl$fileName' : '$baseUrl/$fileName',
    );

    final HttpClientRequest request = await _client.getUrl(uri).timeout(timeout);
    final HttpClientResponse response = await request.close().timeout(timeout);
    if (response.statusCode != HttpStatus.ok) {
      await response.drain<void>();
      return null;
    }
    final String body =
        await utf8.decoder.bind(response).join().timeout(timeout);
    return body.isEmpty ? null : body;
  }
}
