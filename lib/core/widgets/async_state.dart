import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import 'app_button.dart';
import 'error_banner.dart';

/// The three states every data screen needs, in ONE place.
///
/// docs/02-screen-inventory.md asks every screen for loading / empty / error, and
/// the V2 screens had drifted: two of them rendered a bare `Text` on failure, and
/// none of them offered a retry. A screen that says "could not load" with no way
/// to try again is a dead end on a 2 GB phone with a flaky connection.
///
/// Usage:
/// ```dart
/// AsyncStateView<T>(
///   value: ref.watch(someProvider),
///   onRetry: () => ref.invalidate(someProvider),
///   isEmpty: (T data) => data.isEmpty,
///   empty: (BuildContext context) => Text(l10n.planNoContent),
///   builder: (BuildContext context, T data) => MyBody(data),
/// )
/// ```
class AsyncStateView<T> extends StatelessWidget {
  const AsyncStateView({
    super.key,
    required this.value,
    required this.builder,
    this.onRetry,
    this.isEmpty,
    this.empty,
    this.loadingLabel,
    this.errorMessage,
  });

  final AsyncValue<T> value;
  final Widget Function(BuildContext context, T data) builder;

  /// Invalidates the provider. When null, the error state has no retry button —
  /// which is honest for a provider that cannot be re-fetched.
  final VoidCallback? onRetry;

  /// A loaded-but-empty check. Distinct from loading and from error: "there is
  /// nothing here yet" is not a failure.
  final bool Function(T data)? isEmpty;
  final Widget Function(BuildContext context)? empty;

  /// Shown under the spinner when the wait is expected to be long.
  final String? loadingLabel;

  /// Defaults to the shared "could not load" string.
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return value.when(
      loading: () => _Loading(label: loadingLabel),
      error: (Object error, StackTrace stack) => _Error(
        message: errorMessage ?? l10n.goalLoadFailed,
        onRetry: onRetry,
      ),
      data: (T data) {
        final bool nothing = isEmpty?.call(data) ?? false;
        if (nothing) {
          final Widget Function(BuildContext context)? builder = empty;
          return builder == null ? const _Empty() : builder(context);
        }
        return this.builder(context, data);
      },
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading({this.label});

  final String? label;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const CircularProgressIndicator(),
          if (label != null) ...<Widget>[
            const SizedBox(height: 12),
            Text(label!, style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

class _Error extends StatelessWidget {
  const _Error({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        ErrorBanner(message: message),
        if (onRetry != null) ...<Widget>[
          const SizedBox(height: 16),
          AppButton(label: l10n.actionRetry, onPressed: onRetry),
        ],
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Text(l10n.planNoContent, style: Theme.of(context).textTheme.bodyMedium),
    );
  }
}
