import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/config/app_config.dart';
import '../../../core/constants/avatars.dart';
import '../../../core/utils/failure_text.dart';
import '../../../core/utils/field_error.dart';
import '../../../core/utils/field_error_text.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/auth_actions.dart';
import '../../auth/presentation/session_provider.dart';
import '../../premium/presentation/premium_providers.dart';

/// S06 — four fields, no real name required.
class AddChildScreen extends ConsumerStatefulWidget {
  const AddChildScreen({super.key});

  @override
  ConsumerState<AddChildScreen> createState() => _AddChildScreenState();
}

class _AddChildScreenState extends ConsumerState<AddChildScreen> {
  final TextEditingController _nickname = TextEditingController();

  int _classLevel = 6;
  String _medium = 'te';
  String _avatarId = Avatars.defaultId;
  FieldError? _nicknameError;
  String? _banner;
  bool _loading = false;

  @override
  void dispose() {
    _nickname.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final FieldError? nicknameError = Validators.nickname(_nickname.text);
    setState(() {
      _nicknameError = nicknameError;
      _banner = null;
    });
    if (nicknameError != null) return;

    final int existing = ref.read(childrenProvider).value?.length ?? 0;
    // 3 while Premium is not on sale; 1 (free) / 3 (premium) once it is.
    final int limit = ref.read(maxChildrenProvider);
    if (existing >= limit) {
      final bool upsell =
          AppConfig.premiumEnabled && !ref.read(premiumActiveProvider);
      setState(() => _banner =
          upsell ? l10n.childLimitPremiumHint : l10n.childLimitReached);
      return;
    }

    setState(() => _loading = true);
    try {
      await ref.read(authActionsProvider).addChild(
            nickname: _nickname.text,
            classLevel: _classLevel,
            medium: _medium,
            avatarId: _avatarId,
          );
      // Router moves to /track once childIds is non-empty.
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

    final Map<String, String> mediums = <String, String>{
      'te': l10n.mediumTe,
      'en': l10n.mediumEn,
      'bi': l10n.mediumBi,
    };

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.addChildTitle, style: theme.textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(l10n.addChildSubtitle, style: theme.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.lg),
              if (_banner != null) ...<Widget>[
                ErrorBanner(message: _banner!),
                const SizedBox(height: AppSpacing.md),
              ],
              AppTextField(
                label: l10n.nicknameLabel,
                hint: l10n.nicknameHint,
                controller: _nickname,
                maxLength: AppConfig.maxNicknameLength,
                textInputAction: TextInputAction.done,
                enabled: !_loading,
                errorText: _nicknameError == null ? null : l10n.fieldError(_nicknameError!),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(l10n.classLabel, style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  for (final int classLevel in AppConfig.supportedClasses)
                    ChoiceChip(
                      label: Text(l10n.classValue(classLevel)),
                      selected: _classLevel == classLevel,
                      onSelected: _loading
                          ? null
                          : (_) => setState(() => _classLevel = classLevel),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(l10n.mediumLabel, style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget
                    >[
                  for (final MapEntry<String, String> entry in mediums.entries)
                    ChoiceChip(
                      label: Text(entry.value),
                      selected: _medium == entry.key,
                      onSelected: _loading
                          ? null
                          : (_) => setState(() => _medium = entry.key),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(l10n.avatarLabel, style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: <Widget>[
                  for (final AvatarOption option in Avatars.all)
                    GestureDetector(
                      onTap: _loading ? null : () => setState(() => _avatarId = option.id),
                      child: Container(
                        height: 56,
                        width: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _avatarId == option.id
                              ? theme.colorScheme.primary.withValues(alpha: 0.14)
                              : theme.colorScheme.surface,
                          border: Border.all(
                            color: _avatarId == option.id
                                ? theme.colorScheme.primary
                                : theme.dividerColor,
                            width: _avatarId == option.id ? 2 : 1,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(option.emoji, style: const TextStyle(fontSize: 26)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: l10n.addChildAction,
                isLoading: _loading,
                onPressed: _submit,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.addChildPrivacyNote,
                style: theme.textTheme.bodySmall?.copyWith(color: AppColors.steel),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
