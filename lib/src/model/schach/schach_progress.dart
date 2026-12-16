import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:lichess_mobile/src/model/settings/preferences_storage.dart';
import 'package:lichess_mobile/src/model/user/user.dart';

part 'schach_progress.freezed.dart';
part 'schach_progress.g.dart';

/// Number of recent puzzles whose median rating is the level shown on the Puzzles tab.
const kRecentPuzzles = 20;

/// Points that make one step (field) of the mountain path: about 6 solved puzzles, fewer with the
/// bonuses for tempo, series and hard puzzles.
const kPointsPerStep = 200;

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
    final recentRatings = [
      ...current.recentRatings,
      puzzleRating,
    ].reversed.take(kRecentPuzzles).toList().reversed.toList();
    if (!win) {
      await save(current.copyWith(successRun: 0, recentRatings: recentRatings));
      return points;
    }
    final yesterday = schachDay((now ?? DateTime.now()).subtract(const Duration(days: 1)));
    final solved = current.solved + 1;
    // A milestone or a castle reached with the points of this puzzle gives its bonus.
    final stepBefore = stepOfPoints(current.points);
    final stepAfter = stepOfPoints(current.points + points.total);
    var milestone = 0;
    for (var completed = stepBefore - 1; completed < stepAfter - 1; completed++) {
      if (completed % kStepsPerRank == kStepsPerRank - 1) {
        milestone += kRankBonus;
      } else if (completed % kStepsPerRank == kMilestoneStep) {
        milestone += kMilestoneBonus;
      }
    }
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
        recentRatings: recentRatings,
      ),
    );
    return (total: total, base: points.base, bonus: points.bonus, milestone: milestone);
  }

  Future<void> setDailyGoal(int goal) => save(state.copyWith(dailyGoal: goal));
}

/// The step of the mountain path (from 1) reached with [points].
int stepOfPoints(int points) => points ~/ kPointsPerStep + 1;

/// The rank of a castle (from 0). The path has no end: after the last rank, the grandmasters are
/// numbered.
String schachRank(int castle) => castle < kSchachRanks.length
    ? kSchachRanks[castle]
    : '${kSchachRanks.last} ${castle - kSchachRanks.length + 2}';

/// A day as stored in [SchachProgress], in the local time zone: `2026-12-16`.
String schachDay(DateTime time) =>
    '${time.year.toString().padLeft(4, '0')}-${time.month.toString().padLeft(2, '0')}-'
    '${time.day.toString().padLeft(2, '0')}';

@Freezed(fromJson: true, toJson: true)
sealed class const SchachProgress._() with _$SchachProgress implements Serializable {
  const factory({
    /// The puzzle points won in total, which set the step on the mountain path.
    @Default(0) int points,

    /// The number of puzzles solved in total.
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

    /// The ratings of the last [kRecentPuzzles] puzzles played, solved or not.
    @Default(<int>[]) List<int> recentRatings,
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
  int get step => stepOfPoints(points);

  /// The points still to win to reach the next step.
  int get pointsToNextStep => kPointsPerStep - points % kPointsPerStep;

  /// The median rating of the recent puzzles: the level of the puzzles Lichess gives to the
  /// player, which rises with correct solutions and falls with failures. Null before any puzzle.
  int? get puzzleLevel {
    if (recentRatings.isEmpty) return null;
    final sorted = [...recentRatings]..sort();
    final mid = sorted.length ~/ 2;
    return sorted.length.isOdd ? sorted[mid] : ((sorted[mid - 1] + sorted[mid]) / 2).round();
  }

  /// The castle way of the current step, from 0.
  int get castle => (step - 1) ~/ kStepsPerRank;

  /// The current step on the way to the castle, from 0 to [kStepsPerRank] - 1.
  int get castleStep => (step - 1) % kStepsPerRank;

  /// The current rank, one per castle reached.
  String get rank => schachRank(castle);

  /// The next rank, given when the castle is reached.
  String get nextRank => schachRank(castle + 1);
}
