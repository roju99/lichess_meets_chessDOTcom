import 'dart:async';
import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lichess_mobile/src/model/common/chess.dart';
import 'package:lichess_mobile/src/model/common/eval.dart';
import 'package:lichess_mobile/src/model/common/id.dart';
import 'package:lichess_mobile/src/model/engine/engine_utils.dart';
import 'package:lichess_mobile/src/model/engine/evaluation_context.dart';
import 'package:lichess_mobile/src/model/engine/position_evaluator.dart';
import 'package:lichess_mobile/src/model/engine/work.dart';
import 'package:lichess_mobile/src/model/game/game.dart';
import 'package:lichess_mobile/src/model/review/game_rating.dart';
import 'package:lichess_mobile/src/model/review/move_classification.dart';
import 'package:lichess_mobile/src/service/opening_service.dart';
import 'package:logging/logging.dart';

final _logger = Logger('GameReview');

/// The depth at which a position of the review is analysed enough.
const kReviewTargetDepth = 16;

/// The longest the engine may search one position of the review.
const kReviewSearchTime = Duration(milliseconds: 1500);

/// The review of a game: per player, the accuracy, the count of each move symbol, the phases and
/// the game rating.
typedef PlayerReview = ({
  double? accuracy,
  IMap<MoveClass, int> counts,
  IMap<GamePhase, ({double accuracy, MoveClass symbol})> phases,
  GameRatingEstimate? rating,
});

typedef GameReview = ({
  IList<ClassifiedMove> moves,

  /// The capped centipawns of every position, from white's point of view, the first one first.
  IList<int> cps,
  PlayerReview white,
  PlayerReview black,
});

typedef GameReviewState = ({int done, int total, GameReview? review, bool failed});

/// Runs the engine over every position of a game and classifies its moves.
final gameReviewProvider = NotifierProvider.autoDispose
    .family<GameReviewController, GameReviewState, BaseGame>(
      GameReviewController.new,
      name: 'GameReviewProvider',
    );

class GameReviewController(final BaseGame game) extends Notifier<GameReviewState> {
  late final EvaluationContext _context = EvaluationContext(
    id: StringId('review-${game.id}'),
    variant: Variant.standard,
    initialPosition: game.steps.first.position,
  );

  ProviderSubscription<EngineEvaluationState>? _evaluatorSubscription;

  bool _disposed = false;

  @override
  GameReviewState build() {
    ref.onDispose(() {
      _disposed = true;
      _evaluatorSubscription?.close();
    });
    final total = game.steps.length;
    if (game.meta.variant != Variant.standard || total < 2) {
      return (done: 0, total: total, review: null, failed: true);
    }
    scheduleMicrotask(_run);
    return (done: 0, total: total, review: null, failed: false);
  }

  PositionEvaluator get _evaluator {
    final provider = positionEvaluatorProvider(_context);
    _evaluatorSubscription ??= ref.listen(provider, (_, _) {});
    return ref.read(provider.notifier);
  }

  Future<void> _run() async {
    final positions = [for (final s in game.steps) s.position];
    final moves = <NormalMove>[];
    final sans = <String>[];
    for (final s in game.steps.skip(1)) {
      final m = s.sanMove!.move;
      if (m is! NormalMove) {
        state = (done: state.done, total: state.total, review: null, failed: true);
        return;
      }
      moves.add(m);
      sans.add(s.sanMove!.san);
    }

    final lines = <PositionLines>[];
    for (var i = 0; i < positions.length; i++) {
      if (_disposed || !ref.mounted) return;
      final pos = positions[i];
      lines.add(pos.isGameOver ? null : await _analyse(pos, i));
      if (_disposed || !ref.mounted) return;
      state = (done: i + 1, total: positions.length, review: null, failed: false);
    }
    _evaluator.stop();

    final book = await _bookPositions(positions);
    if (_disposed || !ref.mounted) return;

    final classified = classifyMoves(
      positions: positions,
      moves: moves,
      sans: sans,
      lines: lines,
      isBook: (ply) => book.contains(ply),
    );

    final cps = <int>[];
    for (var i = 0; i < positions.length; i++) {
      final l = lines[i];
      if (l != null && l.isNotEmpty) {
        cps.add(cappedCp(l.first));
      } else if (positions[i].isCheckmate) {
        cps.add(positions[i].turn == Side.white ? -1000 : 1000);
      } else {
        cps.add(0);
      }
    }

    final accuracy = gameAccuracy(cps);
    final phases = gamePhases(positions);
    final model = await ref.read(gameRatingModelProvider.future);
    if (_disposed || !ref.mounted) return;

    PlayerReview playerReview(Side side, double? acc) {
      final own = classified.where((m) => m.side == side).toList();
      final counts = <MoveClass, int>{
        for (final c in MoveClass.values) c: own.where((m) => m.moveClass == c).length,
      };
      final byPhase = <GamePhase, ({double accuracy, MoveClass symbol})>{};
      for (final phase in GamePhase.values) {
        final idx = [
          for (final m in own)
            if (m.ply - 1 < phases.length && phases[m.ply - 1] == phase) m.ply - 1,
        ];
        if (idx.isEmpty) continue;
        final accs = [
          for (final i in idx)
            moveAccuracy(
              side == Side.white ? winPercent(cps[i]) : 100 - winPercent(cps[i]),
              side == Side.white ? winPercent(cps[i + 1]) : 100 - winPercent(cps[i + 1]),
            ),
        ];
        final hm = accs.length / accs.map((a) => 1 / math.max(a, 0.01)).reduce((a, b) => a + b);
        final am = accs.reduce((a, b) => a + b) / accs.length;
        final meanLoss =
            own.where((m) => idx.contains(m.ply - 1)).map((m) => m.loss).reduce((a, b) => a + b) /
            idx.length;
        byPhase[phase] = (accuracy: (hm + am) / 2, symbol: phaseSymbol(meanLoss));
      }
      final rating = acc != null
          ? model.estimate(
              speed: game.meta.speed,
              side: side,
              accuracy: acc,
              cps: cps,
              moves: classified,
            )
          : null;
      // Shown on the chess.com scale, which the players of the app know.
      final shownAccuracy = acc != null
          ? model.chessComAccuracy(side: side, accuracy: acc, cps: cps, moves: classified)
          : null;
      return (accuracy: shownAccuracy, counts: IMap(counts), phases: IMap(byPhase), rating: rating);
    }

    final review = (
      moves: IList(classified),
      cps: IList(cps),
      white: playerReview(Side.white, accuracy.white),
      black: playerReview(Side.black, accuracy.black),
    );
    state = (done: state.total, total: state.total, review: review, failed: false);
  }

  /// The plies after which the position is a known opening (the Lichess openings database).
  Future<Set<int>> _bookPositions(List<Position> positions) async {
    final service = ref.read(openingServiceProvider);
    final out = <int>{};
    // Only the opening is worth looking up; the database has nothing past move 20.
    for (var i = 1; i < math.min(positions.length, 41); i++) {
      try {
        final opening = await service.fetchFromFen(positions[i].fen);
        if (opening == null) break;
        out.add(i);
      } catch (e) {
        _logger.warning('Could not look up the opening at ply $i: $e');
        break;
      }
    }
    return out;
  }

  /// The two best engine lines of [position].
  Future<PositionLines> _analyse(Position position, int ply) async {
    final legal = position.legalMoves.values.fold(0, (n, s) => n + s.size);
    final work = EvalWork(
      id: StringId('review-${game.id}'),
      variant: Variant.standard,
      threads: maxEngineCores,
      path: null,
      searchTime: kReviewSearchTime,
      multiPv: legal > 1 ? 2 : 1,
      threatMode: false,
      initialPosition: position,
      steps: IList(const []),
    );
    final completer = Completer<LocalEval?>();
    LocalEval? last;
    late final StreamSubscription<EvalResult> sub;
    sub = _evaluator.evaluate(work).listen((result) {
      last = result.$2;
      if (result.$2.depth >= kReviewTargetDepth && result.$2.pvs.length >= work.multiPv) {
        if (!completer.isCompleted) completer.complete(last);
      }
    });
    final timer = Timer(kReviewSearchTime + const Duration(seconds: 4), () {
      if (!completer.isCompleted) completer.complete(last);
    });
    // The search ends by itself when its time is up: take what it reached.
    final stopWatch = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!completer.isCompleted &&
          last != null &&
          !ref.read(positionEvaluatorProvider(_context)).isComputing) {
        completer.complete(last);
      }
    });
    final eval = await completer.future;
    timer.cancel();
    stopWatch.cancel();
    await sub.cancel();
    if (eval == null) {
      _logger.warning('No eval for ply $ply');
      return const [(uci: '', cp: 0, mate: null)];
    }
    return [
      for (final pv in eval.pvs)
        if (pv.moves.isNotEmpty) (uci: pv.moves.first, cp: pv.cp, mate: pv.mate),
    ];
  }
}
