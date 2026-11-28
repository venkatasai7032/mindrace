import 'package:flutter_test/flutter_test.dart';
import 'package:mindrace/core/content/content_manifest.dart';

void main() {
  group('fromMap', () {
    test('reads the version and file hashes', () {
      final ContentManifest manifest = ContentManifest.fromMap(<String, dynamic>{
        'version': 4,
        'files': <String, String>{
          'questions.json': 'abc',
          'flashcards.json': 'def',
        },
      });

      expect(manifest.version, 4);
      expect(manifest.files, hasLength(2));
      expect(manifest.has('questions.json'), isTrue);
      expect(manifest.has('tips.json'), isFalse);
      expect(manifest.isValid, isTrue);
    });

    test('ignores junk entries instead of throwing', () {
      final ContentManifest manifest = ContentManifest.fromMap(<String, dynamic>{
        'version': '3',
        'files': <String, dynamic>{'questions.json': 12, 'cards.json': 'ok'},
      });

      expect(manifest.version, 0);
      expect(manifest.files, <String, String>{'cards.json': 'ok'});
    });

    test('an empty manifest is not valid', () {
      expect(ContentManifest.empty.isValid, isFalse);
      expect(ContentManifest.fromMap(<String, dynamic>{}).isValid, isFalse);
      expect(
        ContentManifest.fromMap(<String, dynamic>{
          'version': -1,
          'files': <String, String>{'a.json': 'x'},
        }).isValid,
        isFalse,
      );
    });
  });

  group('isNewerThan', () {
    test('compares versions only', () {
      const ContentManifest older =
          ContentManifest(version: 1, files: <String, String>{'a': 'x'});
      const ContentManifest newer =
          ContentManifest(version: 2, files: <String, String>{'a': 'y'});

      expect(newer.isNewerThan(older), isTrue);
      expect(older.isNewerThan(newer), isFalse);
      expect(older.isNewerThan(older), isFalse);
    });
  });

  group('toMap', () {
    test('round-trips', () {
      const ContentManifest manifest =
          ContentManifest(version: 7, files: <String, String>{'q.json': 'h'});
      final ContentManifest back = ContentManifest.fromMap(manifest.toMap());

      expect(back.version, 7);
      expect(back.files['q.json'], 'h');
    });
  });
}
