import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/config/app_config.dart';

/// `parents/{uid}` — the adult account that owns one to three child profiles.
class ParentProfile {
  const ParentProfile({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.birthYear,
    required this.childIds,
    this.consentVersion,
    this.consentAt,
    this.consentId,
    this.pinSet = false,
    this.activeChildId,
    this.languageCode,
  });

  final String uid;
  final String email;
  final String displayName;
  final int birthYear;
  final List<String> childIds;
  final String? consentVersion;
  final DateTime? consentAt;
  final String? consentId;
  final bool pinSet;
  final String? activeChildId;
  final String? languageCode;

  /// Consent is valid only for the *current* notice version — bump the version
  /// in AppConfig and every parent is asked again. That is the law's intent.
  bool get hasConsent =>
      consentAt != null && consentVersion == AppConfig.consentVersion;

  bool get hasChild => childIds.isNotEmpty;

  factory ParentProfile.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};
    final Map<String, dynamic>? settings =
        data['settings'] is Map ? Map<String, dynamic>.from(data['settings'] as Map<dynamic, dynamic>) : null;

    return ParentProfile(
      uid: doc.id,
      email: (data['email'] as String?) ?? '',
      displayName: (data['displayName'] as String?) ?? '',
      birthYear: (data['birthYear'] as num?)?.toInt() ?? 0,
      childIds: ((data['childIds'] as List<dynamic>?) ?? const <dynamic>[])
          .whereType<String>()
          .toList(growable: false),
      consentVersion: data['consentVersion'] as String?,
      consentAt: (data['consentAt'] as Timestamp?)?.toDate(),
      consentId: data['consentId'] as String?,
      pinSet: (data['pinSet'] as bool?) ?? false,
      activeChildId: data['activeChildId'] as String?,
      languageCode: settings?['language'] as String?,
    );
  }
}
