import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/utils/failure_text.dart';
import '../../../core/utils/field_error.dart';
import '../../../core/utils/field_error_text.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/auth_actions.dart';

/// S09 (setup half) — a 4-digit PIN that guards settings, privacy controls and
/// (later) purchases. Stored as a salted hash in the Android Keystore, never in
/// Firestore and never in plain text.
class SetPinScreen extends ConsumerStatefulWidget {
  const SetPinScreen({super.key});

  @override
  ConsumerState<SetPinScreen> createState() => _SetPinScreenState();
}

class _SetPinScreenState extends ConsumerState<SetPinScreen> {
  final TextEditingController _pin = TextEditingController();
  final TextEditingController _confirm = TextEditingController();

  FieldError? _pinError;
  FieldError? _confirmError;
  String? _banner;
  bool _loading = false;

  @override
  void dispose() {
    _pin.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final FieldError? pinError = Validators.pin(_pin.text);
    final FieldError? confirmError = _pin.text == _confirm.text
        ? null
        : (_confirm.text.isEmpty ? FieldError.required : FieldError.pinMismatch);

    setState(() {
      _pinError = pinError;
      _confirmError = confirmError;
      _banner = null;
    });
    if (pinError != null || confirmError != null) return;

    setState(() => _loading = true);
    try {
      await ref.read(authActionsProvider).setParentPin(_pin.text);
    } catch (error) {
      if (!mounted) return;
      setState(() => _banner = l10n.failureText(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const SizedBox(height: AppSpacing.xxl),
              const Text('🔒', style: TextStyle(fontSize: 44)),
              const SizedBox(height: AppSpacing.md),
              Text(l10n.pinTitle, style: theme.textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.pinSubtitle, style: theme.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.xl),
              if (_banner != null) ...<Widget>[
                ErrorBanner(message: _banner!),
                const SizedBox(height: AppSpacing.md),
              ],
              AppTextField(
                label: l10n.pinLabel,
                controller: _pin,
                obscure: true,
                keyboardType: TextInputType.number,
                maxLength: AppConfig.pinLength,
                inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
                textInputAction: TextInputAction.next,
                enabled: !_loading,
                errorText: _pinError == null ? null : l10n.fieldError(_pinError!),
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: l10n.pinConfirmLabel,
                controller: _confirm,
                obscure: true,
                keyboardType: TextInputType.number,
                maxLength: AppConfig.pinLength,
                inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
                textInputAction: TextInputAction.done,
                enabled: !_loading,
                errorText: _confirmError == null ? null : l10n.fieldError(_confirmError!),
              ),
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: l10n.savePinAction,
                isLoading: _loading,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
