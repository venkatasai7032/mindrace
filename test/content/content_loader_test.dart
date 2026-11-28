import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/content/content_loader.dart';
import 'package:mindrace/core/content/content_source.dart';

/// A tiny AssetBundle that serves one string — no `flutter test` asset loading
/// needed, so this test cannot break because of the pubspec.
class _FakeBundle extends CachingAssetBundle {
  _FakeBundle(this.content);

  final String content;

  @override
  Future<ByteData> load(String key) async {
    final Uint8List bytes = Uint8List.fromList(content.codeUnits);
    return ByteData.view(bytes.buffer);
  }
}

class _FakeSource implements ContentSource {
  _FakeSource(this.payload);

  final String? payload;
  int calls = 0;

  @override
  Future<String?> fetch(String fileName) async {
    calls += 1;
    return payload;
  }
}

class _ThrowingSource implements ContentSource {
  @override
  Future<String?> fetch(String fileName) async => throw Exception('offline');
}

/// The "parse" step: uppercase the payload, and reject anything that is not one
/// of the two known values. Mimics the real loaders, which throw FormatException.
String _parse(String raw) {
  final String value = raw.trim();
  if (value != 'bundled' && value != 'remote') {
    throw const FormatException('unexpected content');
  }
  return value;
}

void main() {
  group('offline', () {
    test('returns the bundled content when no remote source is given', () async {
      final ContentLoader loader = ContentLoader(
        fileName: 'questions.json',
        bundle: _FakeBundle('bundled'),
      );

      expect(await loader.loadValidated<String>(_parse), 'bundled');
    });

    test('builds the asset path from the file name', () {
      const ContentLoader loader = ContentLoader(fileName: 'flashcards.json');
      expect(loader.assetPath, 'assets/content/flashcards.json');
    });
  });

  group('remote', () {
    test('uses valid remote content when it is there', () async {
      final _FakeSource source = _FakeSource('remote');
      final ContentLoader loader = ContentLoader(
        fileName: 'questions.json',
        remote: source,
        bundle: _FakeBundle('bundled'),
      );

      expect(await loader.loadValidated<String>(_parse), 'remote');
      expect(source.calls, 1);
    });

    test('keeps the bundled content when the remote copy is missing', () async {
      final ContentLoader loader = ContentLoader(
        fileName: 'questions.json',
        remote: _FakeSource(null),
        bundle: _FakeBundle('bundled'),
      );

      expect(await loader.loadValidated<String>(_parse), 'bundled');
    });

    test('keeps the bundled content when the remote copy is invalid', () async {
      final ContentLoader loader = ContentLoader(
        fileName: 'questions.json',
        remote: _FakeSource('<html>404</html>'),
        bundle: _FakeBundle('bundled'),
      );

      expect(await loader.loadValidated<String>(_parse), 'bundled');
    });

    test('keeps the bundled content when the network throws', () async {
      final ContentLoader loader = ContentLoader(
        fileName: 'questions.json',
        remote: _ThrowingSource(),
        bundle: _FakeBundle('bundled'),
      );

      expect(await loader.loadValidated<String>(_parse), 'bundled');
    });
  });

  group('bundled content that does not parse', () {
    test('still throws — that is a real bug, not a network problem', () async {
      final ContentLoader loader = ContentLoader(
        fileName: 'questions.json',
        remote: _FakeSource('remote'),
        bundle: _FakeBundle('garbage'),
      );

      expect(
        () => loader.loadValidated<String>(_parse),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
