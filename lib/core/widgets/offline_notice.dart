import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_spacing.dart';
import '../../l10n/generated/app_localizations.dart';
import '../services/connectivity_state.dart';

/// A one-line notice that the data on screen came from the cache.
///
/// Deliberately not a radio-state check: "the phone has Wi-Fi" and "Firestore
/// answered from the server" are different questions, and the one that matters to
/// a child who just ticked a habit is the second. The signal is the app's own
/// state (see `ConnectivityState`), so no new plugin is needed.
///
/// There is no dismiss button and no retry: there is nothing for the user to fix,
/// and the copy's only job is to stop a parent thinking the tick was lost.
class OfflineNotice extends StatelessWidget {
  const OfflineNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);

    return Consumer(
      builder: (BuildContext context, WidgetRef ref, Widget? child) {
        final bool offline = ref.watch(isOfflineProvider);
        if (!offline) return const SizedBox.shrink();
        return Container(
          width: double.infinity,
          color: theme.colorScheme.surfaceContainerHighest,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
          child: Row(
            children: <Widget>[
              const Icon(Icons.cloud_off_outlined, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.offlineNotice,
                  style: theme.textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// True when the lap snapshot we are showing came from the local cache.
///
/// `null` metadata (nothing loaded yet, or a provider that has not emitted) is
/// treated as ONLINE: a banner that flashes on every cold start is worse than no
/// banner at all.
final Provider<bool> isOfflineProvider = Provider<bool>((ref) {
  final bool? fromCache = ref.watch(lapFromCacheProvider);
  return fromCache ?? false;
});
