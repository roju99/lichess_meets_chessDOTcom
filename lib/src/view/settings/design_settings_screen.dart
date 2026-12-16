import 'dart:math' as math;

import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lichess_mobile/src/constants.dart';
import 'package:lichess_mobile/src/model/common/chess.dart';
import 'package:lichess_mobile/src/model/settings/board_preferences.dart';
import 'package:lichess_mobile/src/styles/schach_colors.dart';
import 'package:lichess_mobile/src/styles/styles.dart';
import 'package:lichess_mobile/src/utils/chessboard.dart';
import 'package:lichess_mobile/src/utils/navigation.dart';
import 'package:lichess_mobile/src/view/home/schach_home_widgets.dart';
import 'package:lichess_mobile/src/view/settings/board_choice_screen.dart';
import 'package:lichess_mobile/src/view/settings/theme_settings_screen.dart';
import 'package:lichess_mobile/src/widgets/platform.dart';
import 'package:material_ui/material_ui.dart';

/// The boards offered first, as in the design; all the others are in [BoardChoiceScreen].
const _kBoards = [
  (BoardTheme.green, 'Grün'),
  (BoardTheme.brown, 'Braun'),
  (BoardTheme.blue, 'Blau'),
  (BoardTheme.grey, 'Grau'),
];

/// "Brett & Figuren" of the "Schach" design: a preview of the board, the board colors and all the
/// Lichess piece sets, each shown with its own pieces.
class const DesignSettingsScreen({super.key}) extends ConsumerWidget {
  static Route<dynamic> buildRoute() => buildScreenRoute(screen: const DesignSettingsScreen());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boardPrefs = ref.watch(boardPreferencesProvider);
    final notifier = ref.read(boardPreferencesProvider.notifier);
    final width = MediaQuery.sizeOf(context).width;
    final pieceImageSize = (40 * MediaQuery.devicePixelRatioOf(context)).round();

    return PlatformScaffold(
      appBar: const PlatformAppBar(title: Text('Brett & Figuren')),
      body: ListView(
        padding: Styles.bodyPadding.add(MediaQuery.paddingOf(context)),
        children: [
          Center(
            child: StaticChessboard(
              size: math.min(width - 64, 300),
              orientation: Side.white,
              lastMove: const NormalMove(from: Square.e2, to: Square.e4),
              fen: 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
              settings: StaticChessboardSettings.fromBoardSettings(
                boardPrefs
                    .toBoardSettings(Variant.standard, appBrightness: Theme.of(context).brightness)
                    .copyWith(borderRadius: Styles.boardBorderRadius, boxShadow: boardShadows),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const SchachSectionTitle('Brett'),
          Row(
            children: [
              for (final (theme, label) in _kBoards)
                Expanded(
                  child: GestureDetector(
                    onTap: () => notifier.setBoardTheme(theme),
                    child: Column(
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: const BorderRadius.all(Radius.circular(6)),
                            boxShadow: boardPrefs.boardTheme == theme
                                ? const [BoxShadow(color: SchachColors.greenLight, spreadRadius: 3)]
                                : null,
                          ),
                          child: ClipRRect(
                            borderRadius: const BorderRadius.all(Radius.circular(6)),
                            child: SizedBox(
                              width: 52,
                              height: 52,
                              child: GridView.count(
                                crossAxisCount: 2,
                                physics: const NeverScrollableScrollPhysics(),
                                children: [
                                  for (var k = 0; k < 4; k++)
                                    ColoredBox(
                                      color: k == 0 || k == 3
                                          ? theme.colors.lightSquare
                                          : theme.colors.darkSquare,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: boardPrefs.boardTheme == theme
                                ? SchachColors.text
                                : SchachColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => Navigator.of(context).push(BoardChoiceScreen.buildRoute()),
              child: const Text('Alle Bretter'),
            ),
          ),
          const SchachSectionTitle('Figuren (Lichess-Sets)'),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.95,
            children: [
              for (final pieceSet in PieceSet.values)
                Material(
                  color: SchachColors.card,
                  shape: RoundedRectangleBorder(
                    borderRadius: const BorderRadius.all(Radius.circular(8)),
                    side: boardPrefs.pieceSet == pieceSet
                        ? const BorderSide(color: SchachColors.greenLight, width: 2)
                        : BorderSide.none,
                  ),
                  child: InkWell(
                    borderRadius: const BorderRadius.all(Radius.circular(8)),
                    onTap: () async {
                      await notifier.setPieceSet(pieceSet);
                      await precachePieceImages(pieceSet);
                    },
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Image(
                          image: ResizeImage(
                            pieceSet.assets[PieceKind.whiteKnight]!,
                            height: pieceImageSize,
                          ),
                          height: 40,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          pieceSet.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => Navigator.of(context).push(ThemeSettingsScreen.buildRoute()),
              child: const Text('Helligkeit, Farbton und mehr'),
            ),
          ),
        ],
      ),
    );
  }
}
