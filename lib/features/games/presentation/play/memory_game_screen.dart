import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/analytics/analytics_event.dart';
import '../../../../core/analytics/analytics_providers.dart';
import '../../../../core/utils/failure_text.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../lap/domain/lap_engine.dart';
import '../../domain/game_kind.dart';
import '../../domain/memory_board.dart';
import '../game_providers.dart';
import '../widgets/game_result_card.dart';

/// Memory Match: 6 pairs, 90 seconds (spec §7.4).
///
/// The board logic is in `MemoryBoard` (unit-tested); this widget only paints it
/// and runs the clock. One session pays 15 XP / 10 coins, twice a day.
class MemoryGameScreen extends ConsumerStatefulWidget {
  const MemoryGameScreen({super.key});

  @override
  ConsumerState<MemoryGameScreen> createState() => _MemoryGameScreenState();
}

class _MemoryGameScreenState extends ConsumerState<MemoryGameScreen> {
  static const List<String> _faces = <String>['🏎️', '🚙', '🚌', '🚲', '🛴', '🚀'];

  late MemoryBoard _board;
  Timer? _clock;
  Timer? _hideMismatch;
  int _secondsLeft = GameKind.memory.sessionSeconds;
  int _seedOffset = 0;
  bool _finished = false;
  bool _saving = false;
  LedgerWrite? _write;
  String? _error;

  @override
  void initState() {
    super.initState();
    _deal();
    _startClock();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _hideMismatch?.cancel();
    super.dispose();
  }

  void _deal() {
    final int seed = ref.read(gameSeedProvider(GameKind.memory)) + _seedOffset;
    _board = MemoryBoard.deal(seed: seed, pairs: GameKind.memory.startDifficulty);
  }

  void _startClock() {
    _clock?.cancel();
    _secondsLeft = GameKind.memory.sessionSeconds;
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

  void _flip(int index) {
    if (_finished) return;
    final MemoryBoard next = _board.flip(index);
    if (identical(next, _board)) return;

    setState(() => _board = next);

    if (next.mismatchOpen) {
      _hideMismatch?.cancel();
      _hideMismatch = Timer(const Duration(milliseconds: 800), () {
        if (mounted) setState(() => _board = _board.resolveMismatch());
      });
    }
    if (next.isComplete) {
      unawaited(_finish());
    }
  }

  Future<void> _finish() async {
    if (_finished) return;
    _clock?.cancel();
    _hideMismatch?.cancel();
    setState(() {
      _finished = true;
      _saving = true;
      _error = null;
    });

    final AppLocalizations l10n = AppLocalizations.of(context);
    try {
      final LedgerWrite write = await ref.read(completeGameProvider)(
        gameId: GameKind.memory.id,
        score: _board.score,
      );
      ref.read(analyticsProvider).log(
            AnalyticsRecord.of(
              AnalyticsEvent.gameFinished,
              <String, Object>{
                'gameId': GameKind.memory.id,
                'score': _board.score,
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
      _deal();
    });
    _startClock();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.gameMemoryTitle),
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
            Text(
              l10n.gamePairsFound(_board.pairsFound, _board.pairs),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            if (_finished && (_write != null || _saving || _error != null))
              GameResultCard(
                l10n: l10n,
                emoji: '🧠',
                title: l10n.gameResultTitle,
                scoreLine: l10n.gamePairsFound(_board.pairsFound, _board.pairs),
                xp: _write?.xp ?? 0,
                coins: _write?.coins ?? 0,
                practiceOnly: _write != null && _write!.awards.isEmpty,
                saving: _saving,
                error: _error,
                onAgain: _again,
                onDone: () => Navigator.of(context).pop(),
              )
            else
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: AppSpacing.xs,
                crossAxisSpacing: AppSpacing.xs,
                children: <Widget>[
                  for (int i = 0; i < _board.cards.length; i++)
                    _MemoryTile(
                      face: _faces[_board.cards[i].pairId % _faces.length],
                      faceUp: _board.cards[i].faceUp || _board.cards[i].matched,
                      matched: _board.cards[i].matched,
                      onTap: () => _flip(i),
                    ),
                ],
              ),
            if (!_finished) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Text(l10n.gameTapToFlip, style: theme.textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

class _MemoryTile extends StatelessWidget {
  const _MemoryTile({
    required this.face,
    required this.faceUp,
    required this.matched,
    required this.onTap,
  });

  final String face;
  final bool faceUp;
  final bool matched;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Material(
        color: matched
            ? AppColors.success.withValues(alpha: 0.12)
            : (faceUp ? theme.colorScheme.surface : AppColors.primary),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        child: InkWell(
          onTap: matched ? null : onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              border: Border.all(
                color: matched
                    ? AppColors.success
                    : (faceUp ? theme.dividerColor : AppColors.primary),
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              faceUp ? face : '🏁',
              style: const TextStyle(fontSize: 26),
            ),
          ),
        ),
    );
  }
}
