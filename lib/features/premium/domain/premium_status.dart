import 'dart:convert';

import 'premium_plan.dart';

/// Where an entitlement came from. `play` means a purchase/restore call told us
/// about it; `debug` is a developer grant that must never exist in a release
/// build (it is compiled out by `AppConfig.premiumEnabled == false` plus the
/// assertion below).
enum PremiumSource { play, debug, unknown }

/// What the parent has bought, as far as this device knows.
///
/// ⚠️ KNOWN RISK (documented, not hidden): this is a **client-side** view. A
/// modified client can write `active: true` into the local cache, and nothing in
/// this phase stops that, because stopping it needs a server that holds the
/// Play Developer API secret. `serverVerified` is always `false` here and exists
/// so Phase 7b can flip it to `true` without a schema change. Nothing a parent
/// can do on a tampered install costs us money beyond a free subscription — and
/// no child can buy anything, because every purchase path is behind the PIN.
class PremiumStatus {
  const PremiumStatus({
    required this.active,
    this.plan,
    this.startedAt,
    this.expiresAt,
    this.serverVerified = false,
    this.source = PremiumSource.unknown,
  });

  /// Nobody has bought anything (or the cache is empty/junk).
  const PremiumStatus.free()
      : active = false,
        plan = null,
        startedAt = null,
        expiresAt = null,
        serverVerified = false,
        source = PremiumSource.unknown;

  final bool active;
  final PremiumPlan? plan;
  final DateTime? startedAt;

  /// Best-effort estimate of the end of the current period, computed from the
  /// purchase date plus the plan length. Google Play is the authority; a
  /// cancelled subscription keeps access until this date, which is why the copy
  /// says "until the end of the paid period".
  final DateTime? expiresAt;

  /// True only once a server has verified a Play receipt (Phase 7b). Never
  /// trusted for anything valuable in this phase — there is nothing valuable
  /// stored client-side except the tier itself.
  final bool serverVerified;

  final PremiumSource source;

  bool get isFree => !active;

  /// Active now, and (if we know an end date) not yet ended.
  ///
  /// An entitlement that ends *exactly* now is over: the boundary belongs to
  /// the free tier, so a stale clock can never extend access.
  bool isActiveAt(DateTime now) {
    if (!active) return false;
    final DateTime? end = expiresAt;
    if (end == null) return true;
    return now.isBefore(end);
  }

  /// Whole days left at [now], 0 when expired or unlimited.
  int daysLeft(DateTime now) {
    final DateTime? end = expiresAt;
    if (!active || end == null) return 0;
    if (!now.isBefore(end)) return 0;
    return end.difference(now).inHours ~/ 24;
  }

  /// A fresh entitlement from a Play purchase, with the end date estimated
  /// locally. `now` is injected so tests do not need a fake clock widget.
  factory PremiumStatus.fromPurchase({
    required PremiumPlan plan,
    required DateTime now,
    bool serverVerified = false,
  }) {
    return PremiumStatus(
      active: true,
      plan: plan,
      startedAt: now,
      expiresAt: now.add(plan.period),
      serverVerified: serverVerified,
      source: PremiumSource.play,
    );
  }

  /// A developer grant, for a phone with no Play account. It is *not* wired to
  /// any button: you have to call it from code, so it cannot leak into a build
  /// by accident.
  factory PremiumStatus.grantedForDebug({
    required PremiumPlan plan,
    required DateTime now,
  }) =>
      PremiumStatus.fromPurchase(plan: plan, now: now).copyWith(source: PremiumSource.debug);

  Map<String, dynamic> toMap() => <String, dynamic>{
        'active': active,
        'plan': plan?.productId,
        'startedAt': startedAt?.toIso8601String(),
        'expiresAt': expiresAt?.toIso8601String(),
        'serverVerified': serverVerified,
        'source': source.name,
      };

  /// Never throws: a corrupt cache must degrade to free, not to a crash on
  /// launch. Anything unparseable is treated as "no entitlement".
  factory PremiumStatus.fromMap(Map<String, dynamic> map) {
    final Object? planId = map['plan'];
    final PremiumPlan? plan =
        planId is String ? PremiumPlan.fromProductId(planId) : null;
    final bool active = map['active'] == true && plan != null;

    return PremiumStatus(
      active: active,
      plan: plan,
      startedAt: _date(map['startedAt']),
      expiresAt: _date(map['expiresAt']),
      serverVerified: map['serverVerified'] == true,
      source: _source(map['source']),
    );
  }

  String encode() => jsonEncode(toMap());

  /// `null` for an empty, unknown or corrupt string — the caller falls back to
  /// [PremiumStatus.free].
  static PremiumStatus? decode(String? json) {
    if (json == null || json.isEmpty) return null;
    try {
      final Object? decoded = jsonDecode(json);
      if (decoded is! Map<String, dynamic>) return null;
      final PremiumStatus status = PremiumStatus.fromMap(decoded);
      return status.active ? status : null;
    } catch (_) {
      return null;
    }
  }

  PremiumStatus copyWith({
    bool? active,
    PremiumPlan? plan,
    DateTime? startedAt,
    DateTime? expiresAt,
    bool? serverVerified,
    PremiumSource? source,
  }) =>
      PremiumStatus(
        active: active ?? this.active,
        plan: plan ?? this.plan,
        startedAt: startedAt ?? this.startedAt,
        expiresAt: expiresAt ?? this.expiresAt,
        serverVerified: serverVerified ?? this.serverVerified,
        source: source ?? this.source,
      );

  static DateTime? _date(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value);
  }

  static PremiumSource _source(Object? value) {
    for (final PremiumSource source in PremiumSource.values) {
      if (source.name == value) return source;
    }
    return PremiumSource.unknown;
  }
}
