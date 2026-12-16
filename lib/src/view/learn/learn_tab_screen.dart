import 'package:dartchess/dartchess.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lichess_mobile/src/model/learn/learn_level.dart';
import 'package:lichess_mobile/src/model/learn/learn_progress.dart';
import 'package:lichess_mobile/src/model/learn/learn_stages.dart';
import 'package:lichess_mobile/src/model/settings/board_preferences.dart';
import 'package:lichess_mobile/src/styles/schach_colors.dart';
import 'package:lichess_mobile/src/tab_navigation.dart';
import 'package:lichess_mobile/src/utils/l10n_context.dart';
import 'package:lichess_mobile/src/view/home/schach_home_widgets.dart';
import 'package:lichess_mobile/src/view/learn/learn_courses_screen.dart';
import 'package:lichess_mobile/src/view/learn/learn_stage_screen.dart';
import 'package:lichess_mobile/src/view/practice/practice_screen.dart';
import 'package:lichess_mobile/src/widgets/mountain_path.dart';
import 'package:lichess_mobile/src/widgets/platform.dart';
import 'package:lichess_mobile/src/widgets/schach_button.dart';
import 'package:lichess_mobile/src/widgets/schach_panel.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

/// Number of learn stages on the way to one castle of the learn path.
const _kStagesPerCastle = kMountainStages - 1;

/// The names of the castles of the learn path, one per [_kStagesPerCastle] stages.
const _kCastleNames = ['Figuren', 'Grundlagen', 'Profi'];

const _kPieceStages = {
  'rook': PieceKind.whiteRook,
  'bishop': PieceKind.whiteBishop,
  'queen': PieceKind.whiteQueen,
  'king': PieceKind.whiteKing,
  'knight': PieceKind.whiteKnight,
  'pawn': PieceKind.whitePawn,
};

/// The Learn tab of the "Schach" design: the night path to the castle, through the chess basics
/// of Lichess, with the pieces of the chosen piece set on the stones. The next lesson is one tap
/// away; all the courses (basics, practice, coordinates, studies) are in [LearnCoursesScreen].
class const LearnTabScreen({super.key}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(learnProgressProvider).value;
    final pieceAssets = ref.watch(boardPreferencesProvider.select((p) => p.pieceSet.assets));
    final stages = learnStages.toList();
    final nextIndex = progress == null
        ? 0
        : stages.indexWhere((stage) => !progress.isStageComplete(stage));
    final allDone = nextIndex == -1;
    final castle = (allDone ? stages.length - 1 : nextIndex) ~/ _kStagesPerCastle;
    final castleStages = stages.skip(castle * _kStagesPerCastle).take(_kStagesPerCastle).toList();
    final completeInCastle = progress == null
        ? 0
        : castleStages.where((stage) => progress.isStageComplete(stage)).length;
    final nextStage = allDone ? null : stages[nextIndex];
    final castleName = _kCastleNames[castle.clamp(0, _kCastleNames.length - 1)];
    final isLastCastle = (castle + 1) * _kStagesPerCastle >= stages.length;

    void openStage(LearnStage stage) =>
        Navigator.of(context).pushHidingTabBar(LearnStageScreen.buildRoute(stage));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop) {
          ref.read(currentBottomTabProvider.notifier).state = BottomTab.home;
        }
      },
      child: PlatformScaffold(
        appBar: PlatformAppBar(title: Text(context.l10n.learnMenu)),
        extendBodyBehindAppBar: false,
        body: Column(
          children: [
            Expanded(
              child: MountainPath(
                theme: MountainTheme.night,
                stages: [
                  for (final stage in castleStages)
                    MountainStage(
                      state: progress != null && progress.isStageComplete(stage)
                          ? MountainStageState.done
                          : stage == nextStage
                          ? MountainStageState.current
                          : MountainStageState.locked,
                      image: _kPieceStages[stage.key] != null
                          ? pieceAssets[_kPieceStages[stage.key]]
                          : AssetImage('assets/images/learn/${stage.image}.webp'),
                      tinted: !_kPieceStages.containsKey(stage.key),
                      onTap: () => openStage(stage),
                    ),
                ],
                milestone: kMountainStages - 1,
                ribbon: ('Burg geschafft!', 'Abzeichen + nächste Burg'),
                summit: 'Burg ${castle + 1} · $castleName',
                next: isLastCastle
                    ? 'Übungen'
                    : 'Burg ${castle + 2}: ${_kCastleNames[(castle + 1).clamp(0, 2)]}',
              ),
            ),
            SchachPanel(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Burg ${castle + 1}: $castleName',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: SchachColors.text,
                        ),
                      ),
                    ),
                    Text(
                      '$completeInCastle / ${castleStages.length}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: SchachColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SchachProgressBar(
                  value: completeInCastle / castleStages.length,
                  color: const Color(0xFF9A8CFF),
                ),
                const SizedBox(height: 8),
                Text(
                  nextStage != null
                      ? 'Nächste Lektion: ${nextStage.title(context.l10n)} · danach Übungen, '
                            'Koordinaten, Studien'
                      : 'Alle Grundlagen geschafft · weiter mit Übungen, Koordinaten, Studien',
                  style: const TextStyle(fontSize: 13, color: SchachColors.textSecondary),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    SchachSquareButton(
                      icon: Symbols.list_rounded,
                      label: 'Kurse',
                      iconColor: SchachColors.text,
                      onPressed: () => Navigator.of(context).push(LearnCoursesScreen.buildRoute()),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SchachBigButton(
                        label: nextStage != null ? 'Nächste Lektion' : 'Übungen',
                        fontSize: 21,
                        height: 54,
                        onPressed: nextStage != null
                            ? () => openStage(nextStage)
                            : () => Navigator.of(context).push(PracticeScreen.buildRoute()),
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
