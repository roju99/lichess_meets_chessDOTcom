import 'package:flutter_test/flutter_test.dart';
import 'package:lichess_mobile/src/model/schach/schach_progress.dart';

void main() {
  group('computePuzzlePoints', () {
    test('a failed puzzle wins nothing', () {
      final points = computePuzzlePoints(
        win: false,
        puzzleRating: 1800,
        playerRating: 1500,
        solveTime: const Duration(seconds: 5),
        successRun: 4,
      );
      expect(points.total, 0);
    });

    test('a solved puzzle wins 30 to 40 points, plus the bonuses', () {
      final easy = computePuzzlePoints(
        win: true,
        puzzleRating: 1100,
        playerRating: 1500,
        solveTime: const Duration(minutes: 2),
        successRun: 0,
      );
      expect(easy.total, 30);
      final hard = computePuzzlePoints(
        win: true,
        puzzleRating: 1800,
        playerRating: 1500,
        solveTime: const Duration(seconds: 10),
        successRun: 3,
      );
      expect(hard.base, 40);
      expect(hard.bonus, 5 + 10 + 8);
    });
  });

  group('SchachProgress', () {
    test('steps and castles', () {
      const start = SchachProgress.empty;
      expect(start.step, 1);
      expect(start.castle, 0);
      expect(start.castleStep, 0);
      expect(start.rank, 'Bauer');
      expect(start.nextRank, 'Knappe');

      const later = SchachProgress(solved: kPuzzlesPerStep * kStepsPerRank + 7);
      expect(later.castle, 1);
      expect(later.castleStep, 1);
      expect(later.puzzlesToNextStep, 3);
      expect(later.rank, 'Knappe');
    });

    test('the streak of days is lost after a day without a puzzle', () {
      final now = DateTime(2026, 12, 16, 12);
      final progress = SchachProgress(
        streakDays: 4,
        lastSolvedDay: schachDay(DateTime(2026, 12, 15)),
      );
      expect(progress.currentStreak(now), 4);
      expect(progress.currentStreak(DateTime(2026, 12, 18)), 0);
    });
  });
}
