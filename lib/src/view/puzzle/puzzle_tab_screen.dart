import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lichess_mobile/src/model/puzzle/puzzle_angle.dart';
import 'package:lichess_mobile/src/model/puzzle/puzzle_theme.dart';
import 'package:lichess_mobile/src/model/schach/schach_progress.dart';
import 'package:lichess_mobile/src/network/connectivity.dart';
import 'package:lichess_mobile/src/styles/lichess_icons.dart';
import 'package:lichess_mobile/src/styles/schach_colors.dart';
import 'package:lichess_mobile/src/tab_navigation.dart';
import 'package:lichess_mobile/src/utils/l10n_context.dart';
import 'package:lichess_mobile/src/view/home/schach_home_widgets.dart';
import 'package:lichess_mobile/src/view/puzzle/puzzle_overview_screen.dart';
import 'package:lichess_mobile/src/view/puzzle/puzzle_screen.dart';
import 'package:lichess_mobile/src/view/puzzle/storm_screen.dart';
import 'package:lichess_mobile/src/view/puzzle/streak_screen.dart';
import 'package:lichess_mobile/src/widgets/mountain_path.dart';
import 'package:lichess_mobile/src/widgets/platform.dart';
import 'package:lichess_mobile/src/widgets/schach_button.dart';
import 'package:lichess_mobile/src/widgets/schach_panel.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

/// The Puzzles tab of the "Schach" design: the mountain path to the next castle, with the puzzle
/// points, the streak of days, the daily goal and the big "Rätsel lösen" button.
///
/// All the other puzzle modes of Lichess are in [PuzzleOverviewScreen]. The points are won in
/// the puzzle screen ([SchachProgressNotifier.recordPuzzle]).
class const PuzzleTabScreen({super.key}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(schachProgressProvider);
    final isOnline = ref.watch(isDeviceOnlineProvider);
    final now = DateTime.now();
    final todaySolved = progress.solvedToday(now);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop) {
          ref.read(currentBottomTabProvider.notifier).state = BottomTab.home;
        }
      },
      child: PlatformScaffold(
        appBar: PlatformAppBar(
          title: Text(context.l10n.puzzles),
          actions: [
            IconButton(
              tooltip: 'Alle Rätsel',
              icon: const Icon(Symbols.format_list_bulleted_rounded),
              onPressed: () => Navigator.of(context).push(PuzzleOverviewScreen.buildRoute()),
            ),
          ],
        ),
        extendBodyBehindAppBar: false,
        body: Column(
          children: [
            Expanded(child: _EndlessPath(progress: progress)),
            SchachPanel(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    PointsCounter(points: progress.points, gained: progress.lastPoints),
                    const SizedBox(width: 6),
                    const Padding(
                      padding: EdgeInsets.only(bottom: 3),
                      child: Text(
                        'Punkte',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: SchachColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Row(
                        children: [
                          const Icon(
                            Symbols.local_fire_department_rounded,
                            fill: 1,
                            size: 18,
                            color: SchachColors.orange,
                          ),
                          Text(
                            '${progress.currentStreak(now)}',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: SchachColors.orange,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Niveau ${progress.puzzleLevel ?? '–'}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: SchachColors.text,
                          ),
                        ),
                        Text(
                          'Tagesziel $todaySolved / ${progress.dailyGoal}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: SchachColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SchachProgressBar(value: todaySolved / progress.dailyGoal),
                const SizedBox(height: 8),
                Text(
                  'Noch ${progress.pointsToNextStep} Punkte bis Feld ${progress.step + 1} · Niveau = '
                  'Median deiner letzten $kRecentPuzzles Rätsel',
                  style: const TextStyle(fontSize: 13, color: SchachColors.textSecondary),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    SchachSquareButton(
                      icon: LichessIcons.storm,
                      label: 'Storm',
                      onPressed: isOnline
                          ? () => Navigator.of(context).pushHidingTabBar(StormScreen.buildRoute())
                          : null,
                    ),
                    const SizedBox(width: 10),
                    SchachSquareButton(
                      icon: Symbols.local_fire_department_rounded,
                      label: 'Streak',
                      onPressed: isOnline
                          ? () => Navigator.of(context).pushHidingTabBar(StreakScreen.buildRoute())
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SchachBigButton(
                        label: 'Rätsel lösen',
                        fontSize: 21,
                        height: 54,
                        onPressed: () => Navigator.of(context).pushHidingTabBar(
                          PuzzleScreen.buildRoute(angle: const PuzzleTheme(PuzzleThemeKey.mix)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The mountain path of the puzzles, without an end: one scene per castle, stacked upwards, from
/// the first castle at the bottom. It opens on the castle of the current step.
class const _EndlessPath({required final SchachProgress progress}) extends StatefulWidget {
  @override
  State<_EndlessPath> createState() => _EndlessPathState();
}

class _EndlessPathState() extends State<_EndlessPath> {
  ScrollController? _controller;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = widget.progress;
    return LayoutBuilder(
      builder: (context, constraints) {
        final sceneHeight = constraints.maxWidth * kMountainSceneHeight / kMountainSceneWidth;
        final current = progress.castle;
        return ListView.builder(
          reverse: true,
          // Opens with the current castle at the bottom of the view, its path in sight.
          controller: _controller ??= ScrollController(initialScrollOffset: current * sceneHeight),
          itemExtent: sceneHeight,
          itemBuilder: (context, castle) {
            final firstStep = castle * kStepsPerRank;
            final castleStep = castle < current
                ? kStepsPerRank
                : castle == current
                ? progress.castleStep
                : -1;
            final beforeMilestone = castle > current || castleStep <= kMilestoneStep;
            return MountainPath(
              theme: MountainTheme.day,
              stages: [
                for (var k = 0; k < kStepsPerRank; k++)
                  MountainStage(
                    state: k < castleStep
                        ? MountainStageState.done
                        : k == castleStep
                        ? MountainStageState.current
                        : MountainStageState.locked,
                    text: '${firstStep + k + 1}',
                  ),
              ],
              milestone: beforeMilestone ? kMilestoneStep : kMountainStages - 1,
              ribbon: castle < current
                  ? ('Rang: ${schachRank(castle + 1)}', 'erreicht')
                  : beforeMilestone
                  ? ('Etappenziel', '+$kMilestoneBonus Bonuspunkte')
                  : ('Rang: ${schachRank(castle + 1)}', '+$kRankBonus Bonuspunkte'),
              summit: 'Burg ${castle + 1} · ${schachRank(castle + 1)}',
              next: 'Burg ${castle + 2}',
            );
          },
        );
      },
    );
  }
}

/// The puzzle points, counting up to a new value with a "+38" that rises and fades, and a short
/// glow: the subtle animation chosen for the points of a solved puzzle.
class const PointsCounter({required final int points, required final int gained, super.key})
    extends StatefulWidget {
  @override
  State<PointsCounter> createState() => _PointsCounterState();
}

class _PointsCounterState() extends State<PointsCounter> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  late int _from = widget.points;
  int _gain = 0;

  @override
  void didUpdateWidget(PointsCounter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.points > oldWidget.points) {
      _from = oldWidget.points;
      _gain = widget.points - oldWidget.points;
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final count = Curves.easeOut.transform((t / 0.7).clamp(0.0, 1.0));
        final shown = _controller.isAnimating
            ? (_from + (widget.points - _from) * count).round()
            : widget.points;
        // The glow comes up with the count and fades at the end.
        final glow = _controller.isAnimating ? (t < 0.5 ? t * 2 : (1 - t) * 2) : 0.0;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Text(
              formatPoints(shown),
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                height: 1.1,
                color: SchachColors.text,
                shadows: [
                  if (glow > 0)
                    Shadow(
                      color: SchachColors.greenLight.withValues(alpha: 0.8 * glow),
                      blurRadius: 14,
                    ),
                ],
              ),
            ),
            if (_controller.isAnimating && _gain > 0)
              Positioned(
                right: -36,
                top: -10 - 14 * Curves.easeOut.transform(t),
                child: Opacity(
                  opacity: t < 0.75 ? 1 : (1 - t) * 4,
                  child: Text(
                    '+$_gain',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: SchachColors.greenLight,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Points with a dot between thousands, as written in German: 5.542.
String formatPoints(int points) {
  final digits = points.toString();
  final buffer = StringBuffer();
  for (var k = 0; k < digits.length; k++) {
    if (k > 0 && (digits.length - k) % 3 == 0) buffer.write('.');
    buffer.write(digits[k]);
  }
  return buffer.toString();
}
