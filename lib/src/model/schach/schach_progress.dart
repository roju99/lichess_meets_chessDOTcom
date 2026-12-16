import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:lichess_mobile/src/model/settings/preferences_storage.dart';
import 'package:lichess_mobile/src/model/user/user.dart';

part 'schach_progress.freezed.dart';
part 'schach_progress.g.dart';

/// Number of solved puzzles that make one step of the mountain path.
const kPuzzlesPerStep = 5;

/// Number of steps on the way to one castle of the mountain path. Reaching the castle gives the
/// next rank.
const kStepsPerRank = 8;

/// The step of each castle way (from 0) that is a milestone with [kMilestoneBonus] points.
const kMilestoneStep = 5;

/// Bonus points for completing the milestone step of a castle way.
const kMilestoneBonus = 50;

/// Bonus points for reaching a castle, and with it the next rank.
const kRankBonus = 100;

/// The ranks reached on the mountain path, one per castle.
const kSchachRanks = [
  'Bauer',
  'Knappe',
  'Ritter',
  'Burgvogt',
  'Graf',
  'Fürst',
  'Herzog',
  'König',
  'Großmeister',
];

/// Points won for a solved puzzle, as shown by the "+38" animation. [milestone] is the bonus for a
/// milestone or a castle reached with this puzzle, also counted in [total].
typedef PuzzlePoints = ({int total, int base, int bonus, int milestone});

/// Computes the points of a solved puzzle: a base value of 30 to 40 that grows with the difficulty
/// of the puzzle compared to the player's rating, plus a few points for a quick solution, about 10
/// for a running series of correct solutions, and a bonus for hard puzzles.
///
/// A failed puzzle wins nothing, and costs nothing.
PuzzlePoints computePuzzlePoints({
  required bool win,
  required int puzzleRating,
  required int? playerRating,
  required Duration? solveTime,
  required int successRun,
}) {
  if (!win) return (total: 0, base: 0, bonus: 0, milestone: 0);
  final diff = puzzleRating - (playerRating ?? 1500);
  final base = 30 + ((diff + 300) / 60).round().clamp(0, 10);
  final tempo = switch (solveTime?.inSeconds) {
    null => 0,
    < 15 => 5,
    < 30 => 3,
    < 60 => 1,
    _ => 0,
  };
  final series = successRun >= 2 ? 10 : 0;
  final hard = diff >= 200 ? 8 : (diff >= 100 ? 4 : 0);
  final bonus = tempo + series + hard;
  return (total: base + bonus, base: base, bonus: bonus, milestone: 0);
}

final schachProgressProvider = NotifierProvider<SchachProgressNotifier, SchachProgress>(
  SchachProgressNotifier.new,
  name: 'SchachProgressProvider',
);

/// The progress kept only in the app, not on lichess.org: puzzle points, the mountain path, the
/// daily goal and the streak of days in a row with a solved puzzle.
class SchachProgressNotifier()
    extends Notifier<SchachProgress>
    with SessionPreferencesStorage<SchachProgress> {
  @override
  @protected
  PrefCategory get prefCategory => PrefCategory.schachProgress;

  @override
  @protected
  SchachProgress defaults({LightUser? user}) => SchachProgress.empty;

  @override
  SchachProgress fromJson(Map<String, dynamic> json) => SchachProgress.fromJson(json);

  @override
  SchachProgress build() {
    return fetch();
  }

  /// Records the result of a puzzle and returns the points it won.
  Future<PuzzlePoints> recordPuzzle({
    required bool win,
    required int puzzleRating,
    required int? playerRating,
    required Duration? solveTime,
    DateTime? now,
  }) async {
    final today = schachDay(now ?? DateTime.now());
    final current = state.onDay(today);
    final points = computePuzzlePoints(
      win: win,
      puzzleRating: puzzleRating,
      playerRating: playerRating,
      solveTime: solveTime,
      successRun: current.successRun,
    );
    if (!win) {
      await save(current.copyWith(successRun: 0));
      return points;
    }
    final yesterday = schachDay((now ?? DateTime.now()).subtract(const Duration(days: 1)));
    final solved = current.solved + 1;
    // A step is completed with every kPuzzlesPerStep-th puzzle.
    final completedStep = solved % kPuzzlesPerStep == 0 ? solved ~/ kPuzzlesPerStep - 1 : null;
    final milestone = switch (completedStep) {
      final s? when s % kStepsPerRank == kStepsPerRank - 1 => kRankBonus,
      final s? when s % kStepsPerRank == kMilestoneStep => kMilestoneBonus,
      _ => 0,
    };
    final total = points.total + milestone;
    final streak = current.lastSolvedDay == today
        ? current.streakDays
        : current.lastSolvedDay == yesterday
        ? current.streakDays + 1
        : 1;
    await save(
      current.copyWith(
        points: current.points + total,
        solved: solved,
        todaySolved: current.todaySolved + 1,
        successRun: current.successRun + 1,
        streakDays: streak,
        lastSolvedDay: today,
        lastPoints: total,
      ),
    );
    return (total: total, base: points.base, bonus: points.bonus, milestone: milestone);
  }

  Future<void> setDailyGoal(int goal) => save(state.copyWith(dailyGoal: goal));
}

/// A day as stored in [SchachProgress], in the local time zone: `2026-12-16`.
String schachDay(DateTime time) =>
    '${time.year.toString().padLeft(4, '0')}-${time.month.toString().padLeft(2, '0')}-'
    '${time.day.toString().padLeft(2, '0')}';

@Freezed(fromJson: true, toJson: true)
sealed class const SchachProgress._() with _$SchachProgress implements Serializable {
  const factory({
    /// The puzzle points won in total.
    @Default(0) int points,

    /// The number of puzzles solved in total, which sets the step on the mountain path.
    @Default(0) int solved,

    /// The number of puzzles solved on [day].
    @Default(0) int todaySolved,

    /// The day of [todaySolved].
    String? day,

    /// The number of puzzles to solve every day.
    @Default(10) int dailyGoal,

    /// The number of correct solutions in a row.
    @Default(0) int successRun,

    /// The number of days in a row with at least one solved puzzle, up to [lastSolvedDay].
    @Default(0) int streakDays,

    /// The last day with a solved puzzle.
    String? lastSolvedDay,

    /// The points of the last solved puzzle.
    @Default(0) int lastPoints,
  }) = _SchachProgress;

  static const empty = SchachProgress();

  factory fromJson(Map<String, dynamic> json) => _$SchachProgressFromJson(json);

  /// The progress as of [today]: the puzzles solved today start again from 0 on a new day.
  SchachProgress onDay(String today) => day == today ? this : copyWith(day: today, todaySolved: 0);

  /// The streak of days as shown today: it is lost when no puzzle was solved yesterday nor today.
  int currentStreak(DateTime now) {
    final today = schachDay(now);
    final yesterday = schachDay(now.subtract(const Duration(days: 1)));
    return lastSolvedDay == today || lastSolvedDay == yesterday ? streakDays : 0;
  }

  /// The puzzles solved today, as of [now].
  int solvedToday(DateTime now) => day == schachDay(now) ? todaySolved : 0;

  /// The current step on the mountain path, from 1.
  int get step => solved ~/ kPuzzlesPerStep + 1;

  /// The number of puzzles still to solve to reach the next step.
  int get puzzlesToNextStep => kPuzzlesPerStep - solved % kPuzzlesPerStep;

  /// The castle way of the current step, from 0.
  int get castle => (step - 1) ~/ kStepsPerRank;

  /// The current step on the way to the castle, from 0 to [kStepsPerRank] - 1.
  int get castleStep => (step - 1) % kStepsPerRank;

  /// The current rank, one per castle reached.
  String get rank => kSchachRanks[math.min(castle, kSchachRanks.length - 1)];

  /// The next rank, given when the castle is reached, or null at the last one.
  String? get nextRank {
    final next = castle + 1;
    return next < kSchachRanks.length ? kSchachRanks[next] : null;
  }
}
