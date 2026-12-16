import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lichess_mobile/src/model/puzzle/puzzle.dart';
import 'package:lichess_mobile/src/model/puzzle/puzzle_controller.dart';
import 'package:lichess_mobile/src/model/settings/board_preferences.dart';
import 'package:lichess_mobile/src/styles/styles.dart';
import 'package:lichess_mobile/src/utils/l10n_context.dart';
import 'package:lichess_mobile/src/utils/string.dart';
import 'package:lichess_mobile/src/view/account/rating_pref_aware.dart';
import 'package:material_ui/material_ui.dart';

class const PuzzleFeedbackWidget({
  required final Puzzle puzzle,
  required final PuzzleState state,
  required final bool onStreak,
}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    switch (state.mode) {
      case PuzzleMode.view:
        final puzzleRating = context.l10n.puzzleRatingX(puzzle.puzzle.rating.toString());
        final playedXTimes = context.l10n.puzzlePlayedXTimes(puzzle.puzzle.plays).localizeNumbers();
        return FeedbackTile(
          leading: state.result == PuzzleResult.win
              ? Icon(Icons.check, size: 36, color: context.lichessColors.green)
              : null,
          trailing: switch (state.earnedPoints) {
            (:final total, :final milestone, base: _, bonus: _) when total > 0 => PointsGain(
              points: total,
              milestone: milestone,
            ),
            _ => null,
          },
          title: onStreak && state.result == PuzzleResult.lose
              ? const Text(
                  'GAME OVER',
                  style: TextStyle(fontSize: 24, letterSpacing: 2.0),
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                )
              : Text(
                  state.result == PuzzleResult.win
                      ? context.l10n.puzzlePuzzleSuccess
                      : context.l10n.puzzlePuzzleComplete,
                  overflow: TextOverflow.ellipsis,
                ),
          subtitle: onStreak && state.result == PuzzleResult.lose
              ? null
              : RatingPrefAware(
                  orElse: Text('$playedXTimes.', overflow: TextOverflow.ellipsis, maxLines: 2),
                  child: Text(
                    '$puzzleRating. $playedXTimes.',
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                  ),
                ),
        );
      case PuzzleMode.load:
      case PuzzleMode.play:
        if (state.feedback == PuzzleFeedback.bad) {
          return FeedbackTile(
            leading: Icon(Icons.close, size: 36, color: context.lichessColors.red),
            title: Text(context.l10n.puzzleNotTheMove, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              context.l10n.puzzleTrySomethingElse,
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          );
        } else if (state.feedback == PuzzleFeedback.good) {
          return FeedbackTile(
            leading: Icon(Icons.check, size: 36, color: context.lichessColors.green),
            title: Text(context.l10n.puzzleBestMove),
            subtitle: Text(context.l10n.puzzleKeepGoing),
          );
        } else {
          return FeedbackTile(
            leading: SideToPlayPiece(side: state.pov),
            title: Text(context.l10n.yourTurn, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              state.pov == Side.white
                  ? context.l10n.puzzleFindTheBestMoveForWhite
                  : context.l10n.puzzleFindTheBestMoveForBlack,
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          );
        }
    }
  }
}

/// Displays the side to move's king pience on a square matching the board's theme.
class const SideToPlayPiece({required final Side side}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pieceSet = ref.watch(boardPreferencesProvider.select((value) => value.pieceSet));
    final boardPrefs = ref.watch(boardPreferencesProvider);

    final brightness = Theme.of(context).brightness;
    final piece = side == Side.white ? PieceKind.whiteKing : PieceKind.blackKing;
    final asset = pieceSet.assets[piece]!;

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        ColorAdjustFilter(
          brightness: boardPrefs.effectiveBrightness(brightness),
          hue: boardPrefs.hue,
          child: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4.0),
              color: brightness == Brightness.light
                  ? boardPrefs.boardTheme.colors.lightSquare
                  : boardPrefs.boardTheme.colors.darkSquare,
            ),
          ),
        ),
        Image.asset(
          asset.assetName,
          width: 48,
          height: 48,
          bundle: asset.bundle,
          package: asset.package,
        ),
      ],
    );
  }
}

class const FeedbackTile({
  final Widget? leading,
  required final Widget title,
  final Widget? subtitle,
  final Widget? trailing,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final defaultFontSize = DefaultTextStyle.of(context).style.fontSize;

    return Row(
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 16.0)],
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              DefaultTextStyle.merge(
                style: TextStyle(
                  fontSize: defaultFontSize != null ? defaultFontSize * 1.2 : null,
                  fontWeight: FontWeight.bold,
                ),
                child: title,
              ),
              ?subtitle,
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ],
    );
  }
}

/// The points of the app's mountain path won with a solved puzzle: "+38" rising a little and
/// fading in, with a short glow. A milestone bonus is named below it.
class const PointsGain({required final int points, final int milestone = 0, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 900),
      curve: Curves.easeOut,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 10 * (1 - t)), child: child),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '+$points',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: context.lichessColors.green,
              shadows: [
                Shadow(color: context.lichessColors.green.withValues(alpha: 0.6), blurRadius: 10),
              ],
            ),
          ),
          Text(
            milestone > 0 ? 'Punkte, davon $milestone Bonus' : 'Punkte',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
