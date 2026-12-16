import 'package:dartchess/dartchess.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lichess_mobile/src/model/review/move_classification.dart';

// A game of the calibration set (Partie 2), with Stockfish 17.1 lines at depth 14. The expected
// symbols are those of the Python prototype `zugkategorien.py` on the same lines.
const _pgn =
    '1. d4 d5 2. Nf3 Nc6 3. Bf4 Bf5 4. e3 Nb4 5. c3?? Nc2+! 6. Kd2 Nxa1 7. Bd3 Bxd3 8. Kxd3 Qd7 9. Re1?! Qb5+ 10. Kd2 Qxb2+ 11. Qc2? Qxc2# 0-1';

const List<PositionLines> _lines = [
  [(uci: 'e2e4', cp: 40, mate: null), (uci: 'd2d4', cp: 31, mate: null)],
  [(uci: 'd7d5', cp: 28, mate: null), (uci: 'g8f6', cp: 29, mate: null)],
  [(uci: 'c2c4', cp: 24, mate: null), (uci: 'g1f3', cp: 24, mate: null)],
  [(uci: 'e7e6', cp: 24, mate: null), (uci: 'g8f6', cp: 24, mate: null)],
  [(uci: 'c2c4', cp: 60, mate: null), (uci: 'e2e3', cp: 52, mate: null)],
  [(uci: 'c8g4', cp: 28, mate: null), (uci: 'c8f5', cp: 37, mate: null)],
  [(uci: 'c2c4', cp: 39, mate: null), (uci: 'e2e3', cp: 23, mate: null)],
  [(uci: 'e7e6', cp: 26, mate: null), (uci: 'a7a6', cp: 43, mate: null)],
  [(uci: 'f1b5', cp: 54, mate: null), (uci: 'b1a3', cp: 29, mate: null)],
  [(uci: 'b4c2', cp: -262, mate: null), (uci: 'e7e5', cp: 26, mate: null)],
  [(uci: 'e1d2', cp: -273, mate: null), (uci: 'e1e2', cp: -323, mate: null)],
  [(uci: 'c2a1', cp: -271, mate: null), (uci: 'e7e6', cp: -226, mate: null)],
  [(uci: 'f3e5', cp: -283, mate: null), (uci: 'b1a3', cp: -288, mate: null)],
  [(uci: 'f5d3', cp: -309, mate: null), (uci: 'e7e6', cp: -274, mate: null)],
  [(uci: 'd2d3', cp: -304, mate: null), (uci: 'd1a4', cp: -353, mate: null)],
  [(uci: 'e7e6', cp: -307, mate: null), (uci: 'f7f6', cp: -298, mate: null)],
  [(uci: 'f3e5', cp: -277, mate: null), (uci: 'd3d2', cp: -314, mate: null)],
  [(uci: 'd7b5', cp: -414, mate: null), (uci: 'g7g5', cp: -379, mate: null)],
  [(uci: 'c3c4', cp: -426, mate: null), (uci: 'd3d2', cp: -444, mate: null)],
  [(uci: 'b5b2', cp: -444, mate: null), (uci: 'g7g5', cp: -373, mate: null)],
  [(uci: 'd2d3', cp: -453, mate: null), (uci: 'd1c2', cp: null, mate: -1)],
  [(uci: 'b2c2', cp: null, mate: -1), (uci: 'a1c2', cp: -953, mate: null)],
  null,
];

const _expected = [
  'Exzellent',
  'Beste',
  'Exzellent',
  'Gut',
  'Gut',
  'Exzellent',
  'Exzellent',
  'Gut',
  'Patzer',
  'Großartig',
  'Beste',
  'Beste',
  'Exzellent',
  'Beste',
  'Beste',
  'Gut',
  'Ungenau',
  'Beste',
  'Exzellent',
  'Beste',
  'Fehler',
  'Beste',
];

void main() {
  test('classifies the moves like the prototype', () {
    final pgn = PgnGame.parsePgn(_pgn);
    Position pos = Chess.initial;
    final positions = <Position>[pos];
    final moves = <NormalMove>[];
    final sans = <String>[];
    for (final node in pgn.moves.mainline()) {
      final mv = pos.parseSan(node.san)! as NormalMove;
      final (next, san) = pos.makeSan(mv);
      moves.add(mv);
      sans.add(san);
      pos = next;
      positions.add(pos);
    }
    final res = classifyMoves(
      positions: positions,
      moves: moves,
      sans: sans,
      lines: _lines,
      isBook: (_) => false,
    );
    expect(res.map((m) => m.moveClass.label).toList(), _expected);
    // 5. c3?? is a blunder, 5... Nc2+! the only good move.
    expect(res[8].moveClass, MoveClass.blunder);
    expect(res[9].moveClass, MoveClass.great);
  });

  test('gives both players an accuracy', () {
    final acc = gameAccuracy([15, 20, 30, -10, -250, -240, -900, -1000]);
    expect(acc.white, lessThan(acc.black!));
  });
}
