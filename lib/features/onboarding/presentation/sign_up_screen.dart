import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/utils/field_error.dart';
import '../../../core/utils/field_error_text.dart';
import '../../../core/utils/failure_text.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/auth_actions.dart';

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirm = TextEditingController();

  FieldError? _emailError;
  FieldError? _passwordError;
  FieldError? _confirmError;
  String? _banner;
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final FieldError? emailError = Validators.email(_email.text);
    final FieldError? passwordError = Validators.password(_password.text);
    final FieldError? confirmError =
        Validators.passwordConfirm(_confirm.text, _password.text);

    setState(() {
      _emailError = emailError;
      _passwordError = passwordError;
      _confirmError = confirmError;
      _banner = null;
    });
    if (emailError != null || passwordError != null || confirmError != null) return;

    setState(() => _loading = true);
    try {
      await ref.read(authActionsProvider).signUp(
            email: _email.text,
            password: _password.text,
          );
      // The router redirects to the adult check as soon as the session appears.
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
              Text(l10n.signUpTitle, style: theme.textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.signUpSubtitle, style: theme.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.xl),
              if (_banner != null) ...<Widget>[
                ErrorBanner(message: _banner!),
                const SizedBox(height: AppSpacing.md),
              ],
              AppTextField(
                label: l10n.emailLabel,
                hint: l10n.emailHint,
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const <String>[AutofillHints.email],
                prefixIcon: Icons.alternate_email,
                errorText: _emailError == null ? null : l10n.fieldError(_emailError!),
                enabled: !_loading,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: l10n.passwordLabel,
                hint: l10n.passwordHint,
                controller: _password,
                obscure: true,
                textInputAction: TextInputAction.next,
                autofillHints: const <String>[AutofillHints.newPassword],
                errorText: _passwordError == null ? null : l10n.fieldError(_passwordError!),
                enabled: !_loading,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: l10n.confirmPasswordLabel,
                controller: _confirm,
                obscure: true,
                textInputAction: TextInputAction.done,
                errorText: _confirmError == null ? null : l10n.fieldError(_confirmError!),
                enabled: !_loading,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.signUpTermsNote,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: l10n.createAccountAction,
                isLoading: _loading,
                onPressed: _submit,
              ),
              const SizedBox(height: AppSpacing.xs),
              AppButton(
                label: l10n.haveAccountSignIn,
                variant: AppButtonVariant.text,
                onPressed: _loading ? null : () => context.go('/sign-in'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
