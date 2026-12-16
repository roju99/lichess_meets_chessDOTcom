import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';

/// The move symbols of the game review ("Auswertung"), with the same meanings as on chess.com.
///
/// Ported from the prototype `zugkategorien.py` of the project (expected points model of the
/// chess.com help, piece safety for brilliant moves after WintrChess, GPL-3.0).
enum MoveClass(final String label, final String assetName, final String glyph) {
  brilliant('Brillant', 'brilliant', '!!'),
  great('Großartig', 'great', '!'),
  tricky('Tricky', 'tricky', '!?'),
  best('Beste', 'best', ''),
  excellent('Exzellent', 'excellent', ''),
  good('Gut', 'good', ''),
  book('Theorie', 'book', ''),
  inaccuracy('Ungenau', 'inacc', '?!'),
  mistake('Fehler', 'mistake', '?'),
  miss('Verpasst', 'miss', ''),
  blunder('Patzer', 'blunder', '??');

  /// The path of the symbol image.
  String get asset => 'assets/images/review/$assetName.png';
}

/// A line of the engine analysis of a position: its first move, and its score from white's point
/// of view, in centipawns or as a mate.
typedef ReviewLine = ({String uci, int? cp, int? mate});

/// The engine lines of a position, best first: at least one, and the second one when there is
/// another legal move. Null for a position where the game is over.
typedef PositionLines = List<ReviewLine>?;

/// A classified move of a game.
typedef ClassifiedMove = ({
  int ply,
  Side side,
  String san,

  /// The expected points the move lost, from 0 to 1.
  double loss,
  MoveClass moveClass,
});

/// The phase of a game.
enum GamePhase(final String label) {
  opening('Eröffnung'),
  middlegame('Mittelspiel'),
  endgame('Endspiel'),
}

const _kPieceValue = {
  Role.pawn: 1,
  Role.knight: 3,
  Role.bishop: 3,
  Role.rook: 5,
  Role.queen: 9,
  Role.king: 99,
};

/// The chess.com classification thresholds of the expected points loss.
const _kThresholds = [0.02, 0.05, 0.10, 0.20];
const _kLossClasses = [
  MoveClass.excellent,
  MoveClass.good,
  MoveClass.inaccuracy,
  MoveClass.mistake,
  MoveClass.blunder,
];

// ---------------------------------------------------------------------------------------------
// Expected points and Lichess accuracy
// ---------------------------------------------------------------------------------------------

/// The expected points of [line] for the side that moves, white if [moverWhite].
double expectedPoints(ReviewLine line, bool moverWhite, {double grad = 0.0035}) {
  final double w;
  if (line.mate != null) {
    final m = line.mate!;
    w = m != 0 ? (m > 0 ? 1.0 : 0.0) : (moverWhite ? 1.0 : 0.0);
  } else {
    w = 1 / (1 + math.exp(-grad * (line.cp ?? 0)));
  }
  return moverWhite ? w : 1 - w;
}

/// A score from the point of view of the side that moves.
({int? cp, int? mate}) _subjective(ReviewLine line, bool moverWhite) => moverWhite
    ? (cp: line.cp, mate: line.mate)
    : (cp: line.cp != null ? -line.cp! : null, mate: line.mate != null ? -line.mate! : null);

/// The centipawns of [line] from white's point of view, capped at ±1000 (mates count as ±1000).
int cappedCp(ReviewLine line) {
  if (line.mate != null) return line.mate! >= 0 ? 1000 : -1000;
  return (line.cp ?? 0).clamp(-1000, 1000);
}

/// The Lichess win percentage (0 to 100) of [cp], from white's point of view.
double winPercent(int cp) => 50 + 50 * (2 / (1 + math.exp(-0.00368208 * cp)) - 1);

/// The Lichess accuracy of a move from the win percentages before and after it, from the point of
/// view of the side that moves.
double moveAccuracy(double before, double after) {
  if (after >= before) return 100;
  return (103.1668100711649 * math.exp(-0.04354415386753951 * (before - after)) -
          3.166924740191411 +
          1)
      .clamp(0.0, 100.0);
}

double _stdDev(List<double> xs) {
  final mean = xs.reduce((a, b) => a + b) / xs.length;
  final variance = xs.map((x) => (x - mean) * (x - mean)).reduce((a, b) => a + b) / xs.length;
  return math.sqrt(variance);
}

/// The Lichess game accuracy of both players, from the capped centipawns of every position of the
/// game from white's point of view, the initial position first.
///
/// The mean of a volatility weighted mean and a harmonic mean of the move accuracies, as on
/// lichess.org.
({double? white, double? black}) gameAccuracy(List<int> cps) {
  if (cps.length < 2) return (white: null, black: null);
  final wins = [for (final cp in cps) winPercent(cp)];
  final windowSize = (cps.length / 10).floor().clamp(2, 8);
  final windows = [
    for (var i = 0; i < math.max(0, windowSize - 2); i++) wins.take(windowSize).toList(),
    for (var i = 0; i + windowSize <= wins.length; i++) wins.sublist(i, i + windowSize),
  ];
  final weights = [for (final w in windows) _stdDev(w).clamp(0.5, 12.0)];
  final acc = {Side.white: <(double, double)>[], Side.black: <(double, double)>[]};
  for (var i = 0; i + 1 < wins.length; i++) {
    final white = i.isEven;
    final prev = white ? wins[i] : 100 - wins[i];
    final next = white ? wins[i + 1] : 100 - wins[i + 1];
    final weight = i < weights.length ? weights[i] : weights.last;
    acc[white ? Side.white : Side.black]!.add((moveAccuracy(prev, next), weight));
  }
  double? combine(List<(double, double)> xs) {
    if (xs.isEmpty) return null;
    final weighted =
        xs.map((x) => x.$1 * x.$2).reduce((a, b) => a + b) /
        xs.map((x) => x.$2).reduce((a, b) => a + b);
    final harmonic = xs.length / xs.map((x) => 1 / math.max(x.$1, 0.01)).reduce((a, b) => a + b);
    return (weighted + harmonic) / 2;
  }

  return (white: combine(acc[Side.white]!), black: combine(acc[Side.black]!));
}

// ---------------------------------------------------------------------------------------------
// Piece safety (brilliant moves)
// ---------------------------------------------------------------------------------------------

typedef _Attacker = (Square, Role);

List<Square> _attackers(Board board, Square sq, Side color) =>
    board.attacksTo(sq, color).squares.toList();

List<_Attacker> _attackersTransitive(Board board, Square sq, Side color) {
  final res = [for (final s in _attackers(board, sq, color)) (s, board.roleAt(s)!)];
  final seen = {for (final r in res) r.$1};
  final frontier = [for (final r in res) (board, r.$1)];
  while (frontier.isNotEmpty) {
    final (bb, s) = frontier.removeLast();
    if (bb.roleAt(s) == Role.king) continue;
    final old = _attackers(bb, sq, color).toSet()..remove(s);
    final removed = bb.removePieceAt(s);
    for (final r in _attackers(removed, sq, color).toSet().difference(old)) {
      if (seen.contains(r)) continue;
      seen.add(r);
      res.add((r, removed.roleAt(r)!));
      frontier.add((removed, r));
    }
  }
  return res;
}

List<_Attacker> _defenders(Board board, Square sq) {
  final p = board.pieceAt(sq)!;
  List<_Attacker>? best;
  for (final a in _attackers(board, sq, p.color.opposite)) {
    final ap = board.pieceAt(a)!;
    final b = board.removePieceAt(a).setPieceAt(sq, ap);
    final rec = _attackersTransitive(b, sq, p.color);
    if (best == null || rec.length < best.length) best = rec;
  }
  if (best == null) {
    final b = board.setPieceAt(sq, Piece(color: p.color.opposite, role: p.role));
    best = _attackersTransitive(b, sq, p.color);
  }
  return best;
}

bool _pieceSafe(Board board, Square sq, [Role? captured]) {
  final p = board.pieceAt(sq)!;
  final direct = [for (final s in _attackers(board, sq, p.color.opposite)) (s, board.roleAt(s)!)];
  final atk = _attackersTransitive(board, sq, p.color.opposite);
  final dfn = _defenders(board, sq);
  if (captured != null &&
      p.role == Role.rook &&
      _kPieceValue[captured] == 3 &&
      atk.length == 1 &&
      dfn.isNotEmpty &&
      _kPieceValue[atk.first.$2] == 3) {
    return true;
  }
  if (direct.any((d) => _kPieceValue[d.$2]! < _kPieceValue[p.role]!)) return false;
  if (atk.length <= dfn.length || direct.isEmpty) return true;
  final low = direct.map((d) => _kPieceValue[d.$2]!).reduce(math.min);
  if (_kPieceValue[p.role]! < low && dfn.any((d) => _kPieceValue[d.$2]! < low)) return true;
  return dfn.any((d) => d.$2 == Role.pawn);
}

List<Square> _unsafePieces(Board board, Side color, [Role? captured]) {
  final capValue = captured != null ? _kPieceValue[captured]! : 0;
  return [
    for (final (sq, p) in board.pieces)
      if (p.color == color &&
          p.role != Role.pawn &&
          p.role != Role.king &&
          _kPieceValue[p.role]! > capValue &&
          !_pieceSafe(board, sq, captured))
        sq,
  ];
}

List<NormalMove> _legalMoves(Position pos) => [
  for (final MapEntry(key: from, value: tos) in pos.legalMoves.entries)
    for (final to in tos.squares) NormalMove(from: from, to: to),
];

bool _mateInOne(Position pos) {
  for (final m in _legalMoves(pos)) {
    final role = pos.board.roleAt(m.from);
    final promo = role == Role.pawn && (m.to.value >> 3 == 7 || m.to.value >> 3 == 0)
        ? NormalMove(from: m.from, to: m.to, promotion: Role.queen)
        : m;
    if (!pos.isLegal(promo)) continue;
    if (pos.play(promo).isCheckmate) return true;
  }
  return false;
}

/// Whether every capture of the hanging piece on [thrSq] allows an equal counter threat, so that
/// leaving it en prise is no real sacrifice.
bool _hasDangerLevels(Position pos, Square thrSq, Side color) {
  final thrRole = pos.board.roleAt(thrSq)!;
  final caps = pos.turn != color
      ? _legalMoves(pos).where((m) => m.to == thrSq).toList()
      : <NormalMove>[];
  if (caps.isEmpty) return false;
  for (final m in caps) {
    if (!pos.isLegal(m)) continue;
    final b = pos.play(m);
    final relative = _unsafePieces(
      b.board,
      color,
    ).where((sq) => sq != thrSq && _kPieceValue[b.board.roleAt(sq)]! >= _kPieceValue[thrRole]!);
    if (relative.isNotEmpty) continue;
    // A sacrifice whose acceptance leads to mate stays a sacrifice.
    return false;
  }
  return true;
}

bool _trapped(Position pos, Square sq) {
  final p = pos.board.pieceAt(sq)!;
  final b = pos.copyWith(turn: p.color, epSquare: null);
  if (_pieceSafe(b.board, sq)) return false;
  for (final to in b.legalMovesOf(sq).squares) {
    final m = NormalMove(from: sq, to: to);
    if (!b.isLegal(m)) continue;
    final cap = b.board.roleAt(to);
    final bb = b.play(m);
    if (bb.board.pieceAt(to) != null && _pieceSafe(bb.board, to, cap)) return false;
  }
  return true;
}

// ---------------------------------------------------------------------------------------------
// Tricky moves
// ---------------------------------------------------------------------------------------------

enum _Threat() {
  sacrifice,
  mateThreat,
  fork,
}

_Threat? _threatKind(Position pre, NormalMove mv, Side mover, Square? lastMoveTo) {
  if (!pre.isLegal(mv)) return null;
  final captured = pre.board.roleAt(mv.to);
  if (captured != null && lastMoveTo == mv.to) return null; // simple recapture
  final fr = mv.from.value >> 3;
  final tr = mv.to.value >> 3;
  if (captured == null && (mover == Side.white ? tr < fr : tr > fr)) return null; // retreat
  final b = pre.play(mv);
  if (_unsafePieces(b.board, mover, captured).length > _unsafePieces(pre.board, mover).length) {
    return _Threat.sacrifice;
  }
  if (!b.isCheck) {
    final nb = b.copyWith(turn: b.turn.opposite, epSquare: null);
    if (_mateInOne(nb)) return _Threat.mateThreat;
  }
  final piece = b.board.pieceAt(mv.to);
  if (piece == null) return null;
  var targets = 0;
  for (final sq in attacks(piece, mv.to, b.board.occupied).squares) {
    final t = b.board.pieceAt(sq);
    if (t != null &&
        t.color != mover &&
        t.role != Role.pawn &&
        (t.role == Role.king ||
            _kPieceValue[t.role]! > _kPieceValue[piece.role]! ||
            b.board.attacksTo(sq, t.color).isEmpty)) {
      targets++;
    }
  }
  return targets >= 2 ? _Threat.fork : null;
}

// ---------------------------------------------------------------------------------------------
// Phases
// ---------------------------------------------------------------------------------------------

int _majorsMinors(Board b) => (b.knights | b.bishops | b.rooks | b.queens).squares.length;

bool _backrankSparse(Board b) {
  var w = 0;
  var s = 0;
  for (var f = 0; f < 8; f++) {
    final p1 = b.pieceAt(Square(f));
    if (p1 != null && p1.color == Side.white) w++;
    final p8 = b.pieceAt(Square(56 + f));
    if (p8 != null && p8.color == Side.black) s++;
  }
  return w < 4 || s < 4;
}

/// The phase of each move of a game, from the positions before each move and the last one,
/// after Lichess: middlegame from ≤ 10 minor and major pieces or a sparse back rank, endgame from
/// ≤ 6.
List<GamePhase> gamePhases(List<Position> positions) {
  final out = <GamePhase>[];
  var ph = GamePhase.opening;
  for (var i = 0; i + 1 < positions.length; i++) {
    out.add(ph);
    final b = positions[i + 1].board;
    final mm = _majorsMinors(b);
    if (mm <= 6) {
      ph = GamePhase.endgame;
    } else if (ph == GamePhase.opening && (mm <= 10 || _backrankSparse(b))) {
      ph = GamePhase.middlegame;
    }
  }
  return out;
}

// ---------------------------------------------------------------------------------------------
// Classification
// ---------------------------------------------------------------------------------------------

/// Classifies every move of a game.
///
/// [positions] are the positions of the game, the initial one first, [moves] the moves played
/// between them, [lines] the engine lines of each position (one more than the moves), and
/// [isBook] whether a position after a move is a known opening position.
List<ClassifiedMove> classifyMoves({
  required List<Position> positions,
  required List<NormalMove> moves,
  required List<String> sans,
  required List<PositionLines> lines,
  required bool Function(int ply) isBook,
}) {
  final out = <ClassifiedMove>[];
  double? prevLoss;
  for (var i = 0; i < moves.length; i++) {
    final pre = positions[i];
    final b = positions[i + 1];
    final mv = moves[i];
    final mover = pre.turn;
    final mw = mover == Side.white;
    final here = lines[i];
    if (here == null || here.isEmpty) break;
    final top = here.first;
    final second = here.length > 1 ? here[1] : null;
    final captured =
        pre.board.roleAt(mv.to) ??
        (pre.board.roleAt(mv.from) == Role.pawn && mv.from.file != mv.to.file ? Role.pawn : null);
    final ReviewLine after;
    if (b.isCheckmate) {
      after = (uci: '', cp: null, mate: 0);
    } else if (i + 1 >= lines.length || lines[i + 1] == null || lines[i + 1]!.isEmpty) {
      after = (uci: '', cp: 0, mate: null);
    } else {
      after = lines[i + 1]!.first;
    }
    final loss = b.isCheckmate
        ? 0.0
        : math.max(0.0, expectedPoints(top, mw) - expectedPoints(after, mw));
    final topMove = Move.parse(top.uci);
    // Compared by SAN, since the engine and the game may write castling differently.
    final isTop =
        b.isCheckmate ||
        (topMove != null && pre.isLegal(topMove) && pre.makeSan(topMove).$2 == sans[i]);

    MoveClass lab;
    if (_legalMoves(pre).length <= 1) {
      lab = MoveClass.best; // forced, shown as best like on chess.com
    } else if (isBook(i + 1) && loss < 0.05) {
      lab = MoveClass.book;
    } else if (isTop) {
      lab = MoveClass.best;
    } else {
      final k = _kThresholds.indexWhere((t) => loss < t);
      lab = k >= 0 ? _kLossClasses[k] : MoveClass.blunder;
    }

    final sAfter = _subjective(after, mw);
    final sSecond = second != null ? _subjective(second, mw) : null;
    var cand =
        !pre.isCheck &&
        mv.promotion != Role.queen &&
        !(sAfter.cp != null && sAfter.cp! < 0) &&
        !(sAfter.mate != null && sAfter.mate! < 0);
    if (sSecond != null && sSecond.cp != null && sSecond.cp! >= 700) cand = false;
    if (sSecond == null && sAfter.cp != null && sAfter.cp! >= 700) cand = false;

    // Great: the only good move (the second best loses ≥ 10 % expected points).
    if (lab == MoveClass.best &&
        isTop &&
        cand &&
        second != null &&
        !(sAfter.mate != null && sAfter.mate! > 0)) {
      if (math.max(0.0, expectedPoints(top, mw) - expectedPoints(second, mw)) >= 0.10) {
        lab = MoveClass.great;
      }
    }

    // Brilliant: a good move that really sacrifices a piece.
    final notWon = sSecond == null || sSecond.mate != null || sSecond.cp! < 400;
    if ((lab == MoveClass.best || lab == MoveClass.great) &&
        cand &&
        notWon &&
        mv.promotion == null) {
      final prevU = _unsafePieces(pre.board, mover);
      final curU = _unsafePieces(b.board, mover, captured);
      final maxU = curU.isEmpty
          ? 0
          : curU.map((s) => _kPieceValue[b.board.roleAt(s)]!).reduce(math.max);
      final net = maxU - (captured != null ? _kPieceValue[captured]! : 0);
      if (curU.isNotEmpty && net >= 2 && (b.isCheck || curU.length >= prevU.length)) {
        if (!curU.every((s) => _hasDangerLevels(b, s, mover))) {
          final pt = prevU.where((s) => _trapped(pre, s)).toList();
          final ct = curU.where((s) => _trapped(b, s)).toList();
          if (!(ct.length == curU.length || pt.contains(mv.from) || ct.length < pt.length)) {
            lab = MoveClass.brilliant;
          }
        }
      }
    }

    // Tricky: a good or inaccurate move that sets the opponent a hard problem (a sacrifice or a
    // tactical threat), when the best move is not the same kind of threat.
    if ((lab == MoveClass.good || lab == MoveClass.inaccuracy) && loss < 0.10 && !pre.isCheck) {
      final lastTo = i > 0 ? moves[i - 1].to : null;
      final kind = _threatKind(pre, mv, mover, lastTo);
      // Since v3, only sacrifices and mate threats, no more forks.
      if (kind == _Threat.sacrifice || kind == _Threat.mateThreat) {
        final topKind = topMove is NormalMove ? _threatKind(pre, topMove, mover, lastTo) : null;
        if (kind != topKind) lab = MoveClass.tricky;
      }
    }

    // Miss: the opponent just made a mistake, and the chance was not taken.
    if (prevLoss != null &&
        prevLoss >= 0.10 &&
        (lab == MoveClass.inaccuracy || lab == MoveClass.mistake) &&
        loss >= 0.10) {
      lab = MoveClass.miss;
    }

    out.add((ply: i + 1, side: mover, san: sans[i], loss: loss, moveClass: lab));
    prevLoss = loss;
  }
  return out;
}

/// The symbol of a phase from the mean expected points loss of its moves.
MoveClass phaseSymbol(double meanLoss) => meanLoss < 0.005
    ? MoveClass.brilliant
    : meanLoss < 0.01
    ? MoveClass.best
    : meanLoss < 0.02
    ? MoveClass.excellent
    : meanLoss < 0.035
    ? MoveClass.good
    : meanLoss < 0.06
    ? MoveClass.inaccuracy
    : meanLoss < 0.10
    ? MoveClass.mistake
    : MoveClass.blunder;
