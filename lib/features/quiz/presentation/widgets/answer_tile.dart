import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';

/// One of the four answer options.
///
/// Four visual states, all of them kind: normal, removed-by-50-50, the correct
/// answer after the reveal, and "you picked this one and it was wrong". No red
/// X storm, no buzzer — the wrong pick is simply marked and explained.
enum AnswerState { idle, hidden, correct, chosenWrong }

class AnswerTile extends StatelessWidget {
  const AnswerTile({
    super.key,
    required this.label,
    required this.letter,
    required this.state,
    required this.onTap,
  });

  /// `A` · `B` · `C` · `D`
  final String letter;

  final String label;
  final AnswerState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool removed = state == AnswerState.hidden;

    final (Color border, Color background) = switch (state) {
      AnswerState.correct => (
          AppColors.success,
          AppColors.success.withValues(alpha: 0.10),
        ),
      AnswerState.chosenWrong => (
          AppColors.danger,
          AppColors.danger.withValues(alpha: 0.08),
        ),
      AnswerState.hidden || AnswerState.idle => (
          theme.dividerColor,
          theme.colorScheme.surface,
        ),
    };

    return Opacity(
      opacity: removed ? 0.35 : 1,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: InkWell(
          onTap: removed ? null : onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: AppSpacing.minTapTarget),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: border),
            ),
            child: Row(
              children: <Widget>[
                CircleAvatar(
                  radius: 13,
                  backgroundColor: border.withValues(alpha: 0.16),
                  child: Text(
                    letter,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                if (state == AnswerState.correct)
                  const Icon(Icons.check_circle, color: AppColors.success, size: 20),
                if (state == AnswerState.chosenWrong)
                  const Icon(Icons.cancel, color: AppColors.danger, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
