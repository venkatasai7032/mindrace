import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/utils/failure_text.dart';
import '../../../core/utils/field_error.dart';
import '../../../core/utils/field_error_text.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/auth_actions.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();

  FieldError? _emailError;
  String? _banner;
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final FieldError? emailError = Validators.email(_email.text);
    setState(() {
      _emailError = emailError;
      _banner = null;
    });
    if (emailError != null) return;
    if (_password.text.isEmpty) {
      setState(() => _banner = l10n.errRequired);
      return;
    }

    setState(() => _loading = true);
    try {
      await ref.read(authActionsProvider).signIn(
            email: _email.text,
            password: _password.text,
          );
    } catch (error) {
      if (!mounted) return;
      setState(() => _banner = l10n.failureText(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextEditingController controller =
        TextEditingController(text: _email.text);
    final String? email = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(l10n.forgotPasswordTitle),
        content: AppTextField(
          label: l10n.emailLabel,
          controller: controller,
          keyboardType: TextInputType.emailAddress,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: Text(l10n.sendResetAction),
          ),
        ],
      ),
    );
    controller.dispose();
    if (email == null || email.trim().isEmpty || !mounted) return;
    try {
      await ref.read(authActionsProvider).resetPassword(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.resetSent)),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _banner = l10n.failureText(error));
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
              Text(l10n.signInTitle, style: theme.textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.signInSubtitle, style: theme.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.xl),
              if (_banner != null) ...<Widget>[
                ErrorBanner(message: _banner!),
                const SizedBox(height: AppSpacing.md),
              ],
              AppTextField(
                label: l10n.emailLabel,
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
                controller: _password,
                obscure: true,
                textInputAction: TextInputAction.done,
                autofillHints: const <String>[AutofillHints.password],
                errorText: null,
                enabled: !_loading,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _loading ? null : _forgotPassword,
                  child: Text(l10n.forgotPassword),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: l10n.signInAction,
                isLoading: _loading,
                onPressed: _submit,
              ),
              const SizedBox(height: AppSpacing.xs),
              AppButton(
                label: l10n.noAccountCreate,
                variant: AppButtonVariant.text,
                onPressed: _loading ? null : () => context.go('/sign-up'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
