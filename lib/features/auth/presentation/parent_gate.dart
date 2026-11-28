import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'auth_actions.dart';

/// Modal parent gate. Returns `true` only if the PIN was correct.
///
/// This is a UX gate for a shared family phone, not a security boundary: Firestore
/// rules are what actually protect the data, and Google Play re-authenticates the
/// adult before any purchase.
Future<bool> showParentGate(BuildContext context) async {
  final bool? unlocked = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext _) => const ParentGateSheet(),
  );
  return unlocked ?? false;
}

class ParentGateSheet extends ConsumerStatefulWidget {
  const ParentGateSheet({super.key});

  @override
  ConsumerState<ParentGateSheet> createState() => _ParentGateSheetState();
}

class _ParentGateSheetState extends ConsumerState<ParentGateSheet> {
  final TextEditingController _pin = TextEditingController();
  int _attempts = 0;
  bool _locked = false;
  bool _loading = false;
  String? _banner;
  Timer? _unlockTimer;

  @override
  void dispose() {
    _unlockTimer?.cancel();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (_pin.text.length != AppConfig.pinLength || _locked) return;

    setState(() {
      _loading = true;
      _banner = null;
    });
    final bool ok = await ref.read(authActionsProvider).verifyParentPin(_pin.text);
    if (!mounted) return;

    if (ok) {
      Navigator.of(context).pop(true);
      return;
    }

    final int attempts = _attempts + 1;
    setState(() {
      _loading = false;
      _attempts = attempts;
      _pin.clear();
    });

    if (attempts >= AppConfig.pinMaxAttempts) {
      setState(() {
        _locked = true;
        _banner = l10n.gateLocked;
      });
      _unlockTimer = Timer(Duration(seconds: AppConfig.pinLockSeconds), () {
        if (!mounted) return;
        setState(() {
          _locked = false;
          _attempts = 0;
          _banner = null;
        });
      });
    } else {
      setState(() => _banner = l10n.gateWrong(AppConfig.pinMaxAttempts - attempts));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(l10n.gateTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.xxs),
          Text(l10n.gateSubtitle, style: theme.textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.md),
          if (_banner != null) ...<Widget>[
            ErrorBanner(message: _banner!),
            const SizedBox(height: AppSpacing.sm),
          ],
          AppTextField(
            label: l10n.pinLabel,
            controller: _pin,
            obscure: true,
            autofocus: true,
            keyboardType: TextInputType.number,
            maxLength: AppConfig.pinLength,
            inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
            textInputAction: TextInputAction.done,
            enabled: !_locked && !_loading,
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: l10n.gateUnlock,
            isLoading: _loading,
            onPressed: _locked ? null : _submit,
          ),
        ],
      ),
    );
  }
}
