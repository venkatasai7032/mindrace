import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/analytics/analytics_event.dart';
import '../../../../core/analytics/analytics_providers.dart';
import '../../../../core/utils/failure_text.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../auth/presentation/session_provider.dart';
import '../../../lap/domain/lap_engine.dart';
import '../../domain/game_kind.dart';
import '../../domain/quick_maths_round.dart';
import '../game_providers.dart';
import '../widgets/game_result_card.dart';

/// Quick Maths (spec §7.4): 10 questions, 60 seconds, operations by class.
class QuickMathsScreen extends ConsumerStatefulWidget {
  const QuickMathsScreen({super.key});

  @override
  ConsumerState<QuickMathsScreen> createState() => _QuickMathsScreenState();
}

class _QuickMathsScreenState extends ConsumerState<QuickMathsScreen> {
  late QuickMathsRound _round;
  int _seedOffset = 0;
  int _secondsLeft = GameKind.quickMaths.sessionSeconds;
  bool _finished = false;
  bool _saving = false;
  int? _flashValue;
  LedgerWrite? _write;
  String? _error;
  Timer? _clock;
  Timer? _flash;

  @override
  void initState() {
    super.initState();
    _build();
    _startClock();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _flash?.cancel();
    super.dispose();
  }

  void _build() {
    final int classLevel = ref.read(activeChildProvider)?.classLevel ?? 6;
    _round = QuickMathsRound.build(
      seed: ref.read(gameSeedProvider(GameKind.quickMaths)) + _seedOffset,
      classLevel: classLevel,
      count: GameKind.quickMaths.startDifficulty,
    );
  }

  void _startClock() {
    _clock?.cancel();
    _secondsLeft = GameKind.quickMaths.sessionSeconds;
    _clock = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        setState(() => _secondsLeft = 0);
        unawaited(_finish());
        return;
      }
      setState(() => _secondsLeft -= 1);
    });
  }

  void _answer(int value) {
    if (_finished || _round.isComplete) return;

    final QuickMathsRound next = _round.answer(value);
    setState(() {
      _round = next;
      _flashValue = value;
    });

    _flash?.cancel();
    _flash = Timer(const Duration(milliseconds: 220), () {
      if (mounted) setState(() => _flashValue = null);
    });

    if (next.isComplete) {
      unawaited(_finish());
    }
  }

  Future<void> _finish() async {
    if (_finished) return;
    _clock?.cancel();
    _flash?.cancel();
    setState(() {
      _finished = true;
      _saving = true;
      _error = null;
    });

    final AppLocalizations l10n = AppLocalizations.of(context);
    try {
      final LedgerWrite write = await ref.read(completeGameProvider)(
        gameId: GameKind.quickMaths.id,
        score: _round.score,
      );
      ref.read(analyticsProvider).log(
            AnalyticsRecord.of(
              AnalyticsEvent.gameFinished,
              <String, Object>{
                'gameId': GameKind.quickMaths.id,
                'score': _round.score,
                'paid': write.awards.isNotEmpty,
              },
            ),
          );
      if (!mounted) return;
      setState(() {
        _write = write;
        _saving = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = l10n.failureText(error);
      });
    }
  }

  void _again() {
    setState(() {
      _seedOffset += 1;
      _finished = false;
      _saving = false;
      _write = null;
      _error = null;
      _flashValue = null;
      _build();
    });
    _startClock();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.gameQuickMathsTitle),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: Center(
              child: Text(
                l10n.gameTimeLeft(_secondsLeft),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: _secondsLeft <= 10 ? AppColors.danger : null,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${_round.index + 1}/${_round.questions.length}',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                if (_round.streak >= 2) ...<Widget>[
                  const Icon(Icons.local_fire_department,
                      size: 18, color: AppColors.secondary),
                  const SizedBox(width: 4),
                  Text('${_round.streak}', style: theme.textTheme.labelLarge),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (_finished && (_write != null || _saving || _error != null))
              GameResultCard(
                l10n: l10n,
                emoji: '⚡',
                title: l10n.gameResultTitle,
                scoreLine: l10n.quizResultCorrect(_round.correct, _round.questions.length),
                xp: _write?.xp ?? 0,
                coins: _write?.coins ?? 0,
                practiceOnly: _write != null && _write!.awards.isEmpty,
                saving: _saving,
                error: _error,
                onAgain: _again,
                onDone: () => Navigator.of(context).pop(),
              )
            else ...<Widget>[
              AppCard(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                    child: Text(
                      _round.current?.prompt ?? '',
                      style: theme.textTheme.displaySmall,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final int option in _round.current?.options ?? const <int>[])
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: _OptionButton(
                    value: option,
                    highlighted: _flashValue == option,
                    onTap: () => _answer(option),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    required this.value,
    required this.highlighted,
    required this.onTap,
  });

  final int value;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Material(
      color: highlighted
          ? AppColors.primary.withValues(alpha: 0.12)
          : theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Container(
          height: AppSpacing.minTapTarget + 4,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Text('$value', style: theme.textTheme.titleLarge),
        ),
      ),
    );
  }
}
