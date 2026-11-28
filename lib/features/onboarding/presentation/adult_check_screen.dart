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

/// S05 — the 18+ adult check. Creates `parents/{uid}` with name + birth year.
///
/// DPDP note: we ask for a birth *year*, never a full date of birth. It is the
/// minimum needed to prove an adult is opening the account.
class AdultCheckScreen extends ConsumerStatefulWidget {
  const AdultCheckScreen({super.key});

  @override
  ConsumerState<AdultCheckScreen> createState() => _AdultCheckScreenState();
}

class _AdultCheckScreenState extends ConsumerState<AdultCheckScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _year = TextEditingController();

  FieldError? _nameError;
  FieldError? _yearError;
  String? _banner;
  bool _loading = false;

  @override
  void dispose() {
    _name.dispose();
    _year.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final FieldError? nameError =
        _name.text.trim().length < 2 ? FieldError.required : null;
    final FieldError? yearError = Validators.parentBirthYear(_year.text);

    setState(() {
      _nameError = nameError;
      _yearError = yearError;
      _banner = null;
    });
    if (nameError != null || yearError != null) return;

    final int year = int.parse(_year.text.trim());
    setState(() => _loading = true);
    try {
      await ref.read(authActionsProvider).createParentProfile(
            displayName: _name.text,
            birthYear: year,
          );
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
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.adultCheckTitle, style: theme.textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.adultCheckSubtitle, style: theme.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.xl),
              if (_banner != null) ...<Widget>[
                ErrorBanner(message: _banner!),
                const SizedBox(height: AppSpacing.md),
              ],
              AppTextField(
                label: l10n.fullNameLabel,
                hint: l10n.fullNameHint,
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                enabled: !_loading,
                errorText: _nameError == null ? null : l10n.fieldError(_nameError!),
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: l10n.birthYearLabel,
                hint: l10n.birthYearHint,
                controller: _year,
                keyboardType: TextInputType.number,
                maxLength: 4,
                textInputAction: TextInputAction.done,
                inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
                enabled: !_loading,
                errorText: _yearError == null ? null : l10n.fieldError(_yearError!),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.adultCheckPrivacyNote,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: l10n.continueAction,
                isLoading: _loading,
                onPressed: _submit,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                '${AppConfig.grievanceOfficer} · ${AppConfig.grievanceEmail}',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
