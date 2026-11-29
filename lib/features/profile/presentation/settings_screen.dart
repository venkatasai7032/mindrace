import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/utils/failure_text.dart';
import '../../../core/utils/field_error.dart';
import '../../../core/utils/field_error_text.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/config/app_config.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/language_toggle.dart';
import '../../../core/widgets/section_header.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/auth_actions.dart';
import '../../auth/presentation/parent_gate.dart';
import '../../reminders/presentation/reminder_providers.dart';
import '../../premium/presentation/premium_providers.dart';
import '../../premium/presentation/premium_screen.dart';
import 'delete_account.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ReminderSettings reminders = ref.watch(reminderSettingsProvider);
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: <Widget>[
            SectionHeader(title: l10n.settingsLanguage),
            AppCard(
              child: LanguageToggle(
                onChanged: (String code) {
                  // Persist to the parent document too; best-effort (offline is fine).
                  unawaited(ref.read(authActionsProvider).changeLanguage(code));
                },
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            SectionHeader(title: l10n.settingsReminders),
            const SizedBox(height: AppSpacing.xs),
            AppCard(
              padding: EdgeInsets.zero,
              child: SwitchListTile(
                secondary: const Icon(Icons.notifications_outlined),
                title: Text(l10n.settingsRemindersTitle),
                subtitle: Text(l10n.settingsRemindersSubtitle),
                value: reminders.enabled,
                onChanged: (bool value) async {
                  final ReminderController controller =
                      ref.read(reminderSettingsProvider.notifier);
                  final ({int left, bool done}) lap =
                      ref.read(reminderLapStateProvider);
                  if (value) {
                    // Returns false when the platform refused. The switch simply
                    // stays OFF and the subtitle explains why — never a toggle
                    // that reads "on" with nothing queued.
                    final bool ok = await controller.enable(
                      DateTime.now().toUtc(),
                      componentsLeft: lap.left,
                      lapDone: lap.done,
                    );
                    if (!context.mounted) return;
                    if (!ok) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l10n.settingsRemindersUnavailable)),
                      );
                    }
                  } else {
                    await controller.disable();
                  }
                },
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SectionHeader(title: l10n.settingsAccount),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  // Purchases are for the parent only, so this row lives behind
                  // the PIN like every other money-adjacent control.
                  ListTile(
                    leading: const Icon(Icons.workspace_premium_outlined),
                    title: Text(l10n.premiumTitle),
                    subtitle: Text(
                      ref.watch(premiumActiveProvider)
                          ? l10n.premiumActiveBadge
                          : l10n.premiumSettingsSubtitle,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openPremium(context),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.pin_outlined),
                    title: Text(l10n.settingsChangePin),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final bool ok = await showParentGate(context);
                      if (!context.mounted || !ok) return;
                      await showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => const ChangePinSheet(),
                      );
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.shield_outlined),
                    title: Text(l10n.settingsPrivacy),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final bool ok = await showParentGate(context);
                      if (!context.mounted || !ok) return;
                      context.go('/me/privacy');
                    },
                  ),
                  const Divider(height: 1),
                  // Behind the PIN, like everything else that touches the family.
                  const DeleteAccountTile(),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            SectionHeader(title: l10n.settingsAbout),
            AppCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(Icons.help_outline),
                title: Text(l10n.helpTitle),
                subtitle: Text(l10n.helpAbout),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/me/help'),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              child: Column(
                children: <Widget>[
                  _AboutRow(label: l10n.settingsAppVersion, value: AppConfig.appVersion),
                  const SizedBox(height: AppSpacing.xs),
                  _AboutRow(label: l10n.settingsBuild, value: AppConfig.buildTarget),
                  const SizedBox(height: AppSpacing.xs),
                  _AboutRow(
                    label: l10n.settingsConsentVersion,
                    value: AppConfig.consentVersion,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _AboutRow(label: l10n.settingsSupport, value: AppConfig.supportEmail),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: l10n.settingsSignOut,
              variant: AppButtonVariant.secondary,
              onPressed: () async {
                final bool ok = await showParentGate(context);
                if (!ok) return;
                await ref.read(authActionsProvider).signOut();
              },
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              l10n.settingsFooter,
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _AboutRow extends StatelessWidget {
  const _AboutRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      children: <Widget>[
        Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
        Text(value, style: theme.textTheme.bodyMedium),
      ],
    );
  }
}

class ChangePinSheet extends ConsumerStatefulWidget {
  const ChangePinSheet({super.key});

  @override
  ConsumerState<ChangePinSheet> createState() => _ChangePinSheetState();
}

class _ChangePinSheetState extends ConsumerState<ChangePinSheet> {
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

  Future<void> _save() async {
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
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.settingsPinChanged)),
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
          Text(l10n.settingsChangePin, style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.md),
          if (_banner != null) ...<Widget>[
            ErrorBanner(message: _banner!),
            const SizedBox(height: AppSpacing.sm),
          ],
          AppTextField(
            label: l10n.pinLabel,
            controller: _pin,
            obscure: true,
            keyboardType: TextInputType.number,
            maxLength: AppConfig.pinLength,
            inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
            enabled: !_loading,
            errorText: _pinError == null ? null : l10n.fieldError(_pinError!),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            label: l10n.pinConfirmLabel,
            controller: _confirm,
            obscure: true,
            keyboardType: TextInputType.number,
            maxLength: AppConfig.pinLength,
            inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
            enabled: !_loading,
            errorText: _confirmError == null ? null : l10n.fieldError(_confirmError!),
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(label: l10n.actionSave, isLoading: _loading, onPressed: _save),
        ],
      ),
    );
  }
}
