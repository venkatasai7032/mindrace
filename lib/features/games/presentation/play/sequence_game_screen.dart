import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/analytics/analytics_event.dart';
import '../../../../core/analytics/analytics_providers.dart';
import '../../../../core/utils/failure_text.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../lap/domain/lap_engine.dart';
import '../../domain/game_kind.dart';
import '../../domain/sequence_round.dart';
import '../game_providers.dart';
import '../widgets/game_result_card.dart';

/// Sequence Memory (spec §7.4): four pads, watch the pattern, repeat it.
/// One miss is forgiven at the first two levels; after that it ends the run.
class SequenceGameScreen extends ConsumerStatefulWidget {
  const SequenceGameScreen({super.key});

  @override
  ConsumerState<SequenceGameScreen> createState() => _SequenceGameScreenState();
}

class _SequenceGameScreenState extends ConsumerState<SequenceGameScreen> {
  static const List<Color> _padColors = <Color>[
    AppColors.primary,
    AppColors.secondary,
    AppColors.gold,
    Color(0xFF0EA5A5),
  ];

  late SequenceRound _round;
  int _seedOffset = 0;
  bool _showing = false;
  int? _activePad;
  int _secondsLeft = GameKind.sequence.sessionSeconds;
  bool _finished = false;
  bool _saving = false;
  LedgerWrite? _write;
  String? _error;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _round = SequenceRound.start(seed: ref.read(gameSeedProvider(GameKind.sequence)));
    _startClock();
    unawaited(_showSequence());
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  void _startClock() {
    _clock?.cancel();
    _secondsLeft = GameKind.sequence.sessionSeconds;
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

  Future<void> _showSequence() async {
    if (!mounted || _finished) return;
    setState(() => _showing = true);

    for (final int step in _round.sequence) {
      if (!mounted || _finished) return;
      setState(() => _activePad = step);
      await Future<void>.delayed(const Duration(milliseconds: 420));
      if (!mounted || _finished) return;
      setState(() => _activePad = null);
      await Future<void>.delayed(const Duration(milliseconds: 180));
    }

    if (!mounted || _finished) return;
    setState(() => _showing = false);
  }

  void _tap(int pad) {
    if (_showing || _finished || !_round.isPlaying) return;

    final SequenceRound next = _round.input(pad);
    setState(() => _round = next);

    if (next.failed) {
      unawaited(_finish());
      return;
    }
    if (next.completed) {
      setState(() => _showing = true);
      unawaited(_advance());
    }
  }

  Future<void> _advance() async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted || _finished) return;
    setState(() => _round = _round.nextLevel());
    await _showSequence();
  }

  Future<void> _finish() async {
    if (_finished) return;
    _clock?.cancel();
    setState(() {
      _finished = true;
      _saving = true;
      _error = null;
    });

    final AppLocalizations l10n = AppLocalizations.of(context);
    try {
      final LedgerWrite write = await ref.read(completeGameProvider)(
        gameId: GameKind.sequence.id,
        score: _round.score,
      );
      ref.read(analyticsProvider).log(
            AnalyticsRecord.of(
              AnalyticsEvent.gameFinished,
              <String, Object>{
                'gameId': GameKind.sequence.id,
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
      _activePad = null;
      _round = SequenceRound.start(
        seed: ref.read(gameSeedProvider(GameKind.sequence)) + _seedOffset,
      );
    });
    _startClock();
    unawaited(_showSequence());
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.gameSequenceTitle),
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
                    l10n.gameLevel(_round.level),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Text(
                  l10n.gameScoreLabel(_round.score),
                  style: theme.textTheme.labelLarge,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (_finished && (_write != null || _saving || _error != null))
              GameResultCard(
                l10n: l10n,
                emoji: '🎵',
                title: l10n.gameResultTitle,
                scoreLine: l10n.gameLevel(_round.level),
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
                child: Row(
                  children: <Widget>[
                    Icon(
                      _showing ? Icons.visibility : Icons.touch_app,
                      color: AppColors.secondary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        _showing ? l10n.gameWatchPattern : l10n.gameYourTurn,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                children: <Widget>[
                  for (int pad = 0; pad < SequenceRound.pads; pad++)
                    Material(
                      color: _padColors[pad].withValues(
                        alpha: _activePad == pad ? 1 : 0.35,
                      ),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                      child: InkWell(
                        onTap: _showing ? null : () => _tap(pad),
                        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                        child: const SizedBox(height: 70),
                      ),
                    ),
                ],
              ),
              if (_round.lives > 0 && _round.isPlaying) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  l10n.gameKeepGoing,
                  style: theme.textTheme.bodySmall,
                ),
              ],
              if (_finished && _write == null && !_saving && _error == null)
                AppButton(
                  label: l10n.gameRestart,
                  onPressed: _again,
                ),
            ],
          ],
        ),
      ),
    );
  }
}
