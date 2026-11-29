import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/lap/presentation/lap_providers.dart';

/// "Did the last snapshot come from the server, or from the local cache?"
///
/// HOW THIS WORKS WITHOUT A PLUGIN: Firestore reports `isFromCache` on every
/// snapshot it delivers, so the answer arrives free with data the app already
/// reads. A radio check would answer a different question ("is Wi-Fi on?") and
/// would need a new dependency to get it wrong more often.
///
/// `null` means "no answer yet" and every consumer must treat it as ONLINE: a
/// banner that flashes on each cold start is worse than no banner.
///
/// The flag is written by the lap listener (`lapRepository.watchLap`); this
/// provider only reads it and folds in "has anything loaded yet".
final StreamProvider<bool> lapFromCacheStreamProvider =
    StreamProvider<bool>((ref) {
  final LapTarget? target = ref.watch(lapTargetProvider);
  final String? dateKey = ref.watch(todayKeyProvider).value;
  if (target == null || dateKey == null) {
    return const Stream<bool>.empty();
  }
  return ref.watch(lapRepositoryProvider).watchLapFromCache(
        childId: target.childId,
        dateKey: dateKey,
      );
});

/// null = no answer yet (treated as online), true = cached, false = server.
final Provider<bool?> lapFromCacheProvider = Provider<bool?>((ref) {
  final lap = ref.watch(todayLapProvider);
  if (!lap.hasValue) return null; // nothing loaded: unknown, not offline
  return ref.watch(lapFromCacheStreamProvider).valueOrNull;
});
