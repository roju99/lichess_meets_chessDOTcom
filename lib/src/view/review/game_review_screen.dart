import 'package:dartchess/dartchess.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lichess_mobile/src/model/analysis/analysis_controller.dart';
import 'package:lichess_mobile/src/model/game/game.dart';
import 'package:lichess_mobile/src/model/review/game_review_controller.dart';
import 'package:lichess_mobile/src/model/review/move_classification.dart';
import 'package:lichess_mobile/src/styles/schach_colors.dart';
import 'package:lichess_mobile/src/utils/l10n_context.dart';
import 'package:lichess_mobile/src/utils/navigation.dart';
import 'package:lichess_mobile/src/view/analysis/analysis_screen.dart';
import 'package:lichess_mobile/src/view/game/status_l10n.dart';
import 'package:lichess_mobile/src/widgets/platform.dart';
import 'package:lichess_mobile/src/widgets/schach_button.dart';
import 'package:material_ui/material_ui.dart';

/// The game review ("Auswertung"): the result, the evaluation curve, the accuracy and the game
/// rating of both players, the move symbols and the phases of the game.
///
/// The first view after a game, and the one "Auswertung ansehen" opens for a past game (then
/// without the rematch and new game buttons). Always shown without the tab bar: push it with
/// `pushHidingTabBar` from a tab screen.
class const GameReviewScreen({
  required final BaseGame game,
  required final AnalysisOptions? analysisOptions,
  final VoidCallback? onRematch,
  final VoidCallback? onNewGame,
  super.key,
}) extends ConsumerWidget {
  static Route<dynamic> buildRoute({
    required BaseGame game,
    required AnalysisOptions? analysisOptions,
    VoidCallback? onRematch,
    VoidCallback? onNewGame,
  }) {
    return buildScreenRoute(
      screen: GameReviewScreen(
        game: game,
        analysisOptions: analysisOptions,
        onRematch: onRematch,
        onNewGame: onNewGame,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviewState = ref.watch(gameReviewProvider(game));
    final review = reviewState.review;
    final pov = game.youAre ?? Side.white;
    final opponent = pov == Side.white ? game.black : game.white;
    final myReview = review == null ? null : (pov == Side.white ? review.white : review.black);
    final oppReview = review == null ? null : (pov == Side.white ? review.black : review.white);
    final isSpectator = game.youAre == null;

    final title = game.winner == null
        ? 'Remis'
        : isSpectator
        ? (game.winner == Side.white ? 'Weiß gewinnt' : 'Schwarz gewinnt')
        : game.winner == pov
        ? 'Gewonnen!'
        : 'Verloren';
    final status = gameStatusL10n(
      context,
      variant: game.meta.variant,
      status: game.status,
      lastPosition: game.lastPosition,
      winner: game.winner,
      isThreefoldRepetition: game.isThreefoldRepetition,
    );
    final meLabel = isSpectator ? 'Weiß' : 'Du';
    final oppLabel = isSpectator ? 'Schwarz' : 'Gegner';

    return PlatformScaffold(
      appBar: const PlatformAppBar(title: Text('Auswertung')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24).add(MediaQuery.paddingOf(context)),
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
          ),
          Text(
            '$status · ${opponent.displayName(context.l10n)}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: SchachColors.textSecondary),
          ),
          const SizedBox(height: 16),
          if (reviewState.failed)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Für diese Partie ist keine Auswertung möglich.',
                textAlign: TextAlign.center,
              ),
            )
          else if (review == null) ...[
            Text(
              'Stockfish prüft Stellung ${reviewState.done} von ${reviewState.total} …',
              textAlign: TextAlign.center,
              style: const TextStyle(color: SchachColors.textSecondary),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(4)),
              child: LinearProgressIndicator(
                value: reviewState.total > 0 ? reviewState.done / reviewState.total : null,
                minHeight: 8,
                color: SchachColors.green,
                backgroundColor: SchachColors.cardHigh,
              ),
            ),
          ] else ...[
            SizedBox(
              height: 90,
              child: CustomPaint(painter: _EvalCurvePainter(review.cps.toList())),
            ),
            const SizedBox(height: 16),
            _ReviewRow(
              label: 'Genauigkeit',
              left: _ValueBox(myReview!.accuracy?.toStringAsFixed(1) ?? '–', highlight: true),
              right: _ValueBox(oppReview!.accuracy?.toStringAsFixed(1) ?? '–'),
            ),
            const SizedBox(height: 8),
            _ReviewRow(
              label: 'Spielbewertung',
              left: _ValueBox(
                myReview.rating != null ? '≈${myReview.rating!.value}' : '–',
                highlight: true,
              ),
              right: _ValueBox(oppReview.rating != null ? '≈${oppReview.rating!.value}' : '–'),
            ),
            _ReviewRow(
              label: '',
              left: Text(meLabel, textAlign: TextAlign.center, style: _kCaption),
              right: Text(oppLabel, textAlign: TextAlign.center, style: _kCaption),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 4, bottom: 8),
              child: Text(
                'Spielbewertung: Leistung dieser einen Partie auf chess.com-Skala, grob geschätzt '
                '(im Mittel ca. 320 Punkte neben der echten Wertung).',
                style: _kCaption,
              ),
            ),
            for (final c in MoveClass.values)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        c.label,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                    ),
                    SizedBox(
                      width: 44,
                      child: Text(
                        '${myReview.counts[c] ?? 0}',
                        textAlign: TextAlign.center,
                        style: _kCount,
                      ),
                    ),
                    Image.asset(c.asset, width: 28, height: 28),
                    SizedBox(
                      width: 44,
                      child: Text(
                        '${oppReview.counts[c] ?? 0}',
                        textAlign: TextAlign.center,
                        style: _kCount,
                      ),
                    ),
                  ],
                ),
              ),
            const Divider(height: 24),
            const Text('Partiephasen', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 6),
            for (final phase in GamePhase.values)
              if (myReview.phases[phase] != null || oppReview.phases[phase] != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          phase.label,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                      ),
                      _PhaseCell(myReview.phases[phase]),
                      const SizedBox(width: 24),
                      _PhaseCell(oppReview.phases[phase]),
                    ],
                  ),
                ),
          ],
          const SizedBox(height: 24),
          if (onRematch != null || onNewGame != null) ...[
            Row(
              children: [
                if (onRematch != null)
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: onRematch,
                      child: Text(context.l10n.rematch),
                    ),
                  ),
                if (onRematch != null && onNewGame != null) const SizedBox(width: 10),
                if (onNewGame != null)
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: onNewGame,
                      child: const Text('Neue Partie'),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          if (analysisOptions != null)
            SchachBigButton(
              label: 'Analyse starten',
              height: 54,
              fontSize: 21,
              onPressed: () =>
                  Navigator.of(context).push(AnalysisScreen.buildRoute(analysisOptions!)),
            ),
        ],
      ),
    );
  }
}

const _kCaption = TextStyle(fontSize: 12, color: SchachColors.textMuted);
const _kCount = TextStyle(fontWeight: FontWeight.w800, fontSize: 17);

/// A row of the review with a label and the values of both players, the own one on the left.
class const _ReviewRow({
  required final String label,
  required final Widget left,
  required final Widget right,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        ),
        SizedBox(width: 84, child: left),
        const SizedBox(width: 10),
        SizedBox(width: 84, child: right),
      ],
    );
  }
}

/// A value box of the review: light for the own value, dark for the opponent's.
class const _ValueBox(final String text, {final bool highlight = false}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: highlight ? const Color(0xFFF2F0EA) : SchachColors.cardHigh,
        borderRadius: const BorderRadius.all(Radius.circular(8)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 20,
            color: highlight ? SchachColors.bar : SchachColors.text,
          ),
        ),
      ),
    );
  }
}

/// A phase of the game for one player: its symbol, with the accuracy below it.
class const _PhaseCell(final ({double accuracy, MoveClass symbol})? phase) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 64,
      child: phase == null
          ? const Text('–', textAlign: TextAlign.center)
          : Column(
              children: [
                Image.asset(phase!.symbol.asset, width: 28, height: 28),
                Text(phase!.accuracy.toStringAsFixed(0), style: _kCaption),
              ],
            ),
    );
  }
}

/// The evaluation curve of the game: white's advantage above the middle line, black's below it.
class _EvalCurvePainter(final List<int> cps) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = SchachColors.cardHigh;
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8)), bg);
    if (cps.length < 2) return;
    double y(int cp) {
      final w = winPercent(cp) / 100; // 0..1, white's chances
      return size.height * (1 - w);
    }

    final path = Path()..moveTo(0, size.height);
    for (var i = 0; i < cps.length; i++) {
      path.lineTo(size.width * i / (cps.length - 1), y(cps[i]));
    }
    path
      ..lineTo(size.width, size.height)
      ..close();
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8)));
    canvas.drawPath(path, Paint()..color = const Color(0xFFF2F0EA));
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      Paint()
        ..color = SchachColors.textMuted
        ..strokeWidth = 1,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EvalCurvePainter oldDelegate) => oldDelegate.cps != cps;
}
