/// The content manifest (`assets/content/manifest.json`).
///
/// Phase 8 replaces "content ships only inside the APK" with "content ships
/// inside the APK **and** can be refreshed from hosting". Two rules keep that
/// safe for children on 2G:
///
/// 1. **Offline first.** The bundled copy always loads; remote content is an
///    optimisation, never a requirement.
/// 2. **Validate before use.** A remote payload must parse with the same
///    validators as the bundled one, or it is thrown away (see
///    `ContentLoader`). No half-written content, no crash.
class ContentManifest {
  const ContentManifest({required this.version, required this.files});

  final int version;

  /// File name → sha256 of the exact bytes (written by `tool/build_content.py`).
  final Map<String, String> files;

  static const String assetPath = 'assets/content/manifest.json';
  static const String manifestFile = 'manifest.json';

  bool has(String fileName) => files.containsKey(fileName);

  /// Local manifest that never offers a newer version — used when the app runs
  /// without a configured hosting URL.
  static const ContentManifest empty =
      ContentManifest(version: 0, files: <String, String>{});

  factory ContentManifest.fromMap(Map<String, dynamic> map) {
    final Object? rawFiles = map['files'];
    final Map<String, String> files = <String, String>{};
    if (rawFiles is Map<dynamic, dynamic>) {
      rawFiles.forEach((Object? key, Object? value) {
        if (key is String && value is String) files[key] = value;
      });
    }
    final Object? rawVersion = map['version'];
    return ContentManifest(
      version: rawVersion is num ? rawVersion.toInt() : 0,
      files: Map<String, String>.unmodifiable(files),
    );
  }

  bool isNewerThan(ContentManifest other) => version > other.version;

  /// A manifest with no files or a non-positive version is treated as "no
  /// remote content" rather than as a payload to trust.
  bool get isValid => version > 0 && files.isNotEmpty;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'version': version,
        'files': files,
      };
}
