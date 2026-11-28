import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../lap/data/daily_task_catalog.dart';

/// One habit row, used by both the Track screen and the Tasks screen.
///
/// States: idle → tapping (spinner) → done. Never shows a red X: a habit you
/// did not do yet is simply "not yet", which is the kind-failure rule from the
/// product spec.
class TaskTile extends StatelessWidget {
  const TaskTile({
    super.key,
    required this.task,
    required this.languageCode,
    required this.done,
    required this.busy,
    required this.onTap,
    required this.awardLabel,
    required this.markLabel,
    required this.doneLabel,
    this.enabled = true,
    this.showWhy = true,
  });

  final DailyTask task;

  /// `te` or `en` — comes from the active locale, same as the ARB strings.
  final String languageCode;

  final bool done;

  /// A write is in flight for this task (disable the tap, show a spinner).
  final bool busy;

  final VoidCallback onTap;
  final String awardLabel;
  final String markLabel;
  final String doneLabel;
  final bool enabled;
  final bool showWhy;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final backgroundColor = done ? AppColors.success.withValues(alpha: 0.08) : null;
    final borderColor = done ? AppColors.success.withValues(alpha: 0.40) : null;

    return AppCard(
      onTap: (done || busy || !enabled) ? null : onTap,
      backgroundColor: backgroundColor,
      borderColor: borderColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(task.emoji, style: const TextStyle(fontSize: 26)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      task.title(languageCode),
                      style: theme.textTheme.titleSmall,
                    ),
                    if (showWhy) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        task.why(languageCode),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              _StatusIcon(done: done, busy: busy),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: <Widget>[
              Text(
                awardLabel,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: AppColors.gold,
                ),
              ),
              const Spacer(),
              Text(
                done ? doneLabel : markLabel,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: done ? AppColors.successText : theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusIcon extends StatelessWidget {
  const _StatusIcon({required this.done, required this.busy});

  final bool done;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    if (busy) {
      return const SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(strokeWidth: 2.4),
      );
    }
    if (done) {
      return const Icon(Icons.check_circle, color: AppColors.success, size: 26);
    }
    return const Icon(Icons.radio_button_unchecked, color: AppColors.steel, size: 26);
  }
}
