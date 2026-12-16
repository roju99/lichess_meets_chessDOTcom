import 'package:dartchess/dartchess.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lichess_mobile/src/model/analysis/analysis_controller.dart';
import 'package:lichess_mobile/src/model/auth/auth_controller.dart';
import 'package:lichess_mobile/src/model/board_editor/board_vision.dart';
import 'package:lichess_mobile/src/model/common/chess.dart';
import 'package:lichess_mobile/src/model/common/id.dart';
import 'package:lichess_mobile/src/network/connectivity.dart';
import 'package:lichess_mobile/src/styles/schach_colors.dart';
import 'package:lichess_mobile/src/tab_navigation.dart';
import 'package:lichess_mobile/src/view/analysis/analysis_screen.dart';
import 'package:lichess_mobile/src/view/board_editor/board_editor_screen.dart';
import 'package:lichess_mobile/src/view/board_editor/board_from_image.dart';
import 'package:lichess_mobile/src/view/explorer/opening_explorer_screen.dart';
import 'package:lichess_mobile/src/view/more/import_pgn_screen.dart';
import 'package:lichess_mobile/src/view/user/game_history_screen.dart';
import 'package:lichess_mobile/src/widgets/platform.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

/// The "Analyse" tab of the "Schach" design: the analysis board, loading a game or position, the
/// opening explorer and the own games, which replaces the "Watch" tab of Lichess.
class const AnalysisTabScreen({super.key}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOnline = ref.watch(isDeviceOnlineProvider);
    final authUser = ref.watch(authControllerProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop) {
          ref.read(currentBottomTabProvider.notifier).state = BottomTab.home;
        }
      },
      child: PlatformScaffold(
        appBar: const PlatformAppBar(title: Text('Analyse'), centerTitle: false),
        body: ListView(
          controller: analysisScrollController,
          padding: const EdgeInsets.all(16.0).add(MediaQuery.paddingOf(context)),
          children: [
            _AnalysisEntry(
              icon: Symbols.biotech_rounded,
              title: 'Analysebrett',
              subtitle: 'Freie Analyse mit Stockfish',
              onTap: () => Navigator.of(context).pushHidingTabBar(
                AnalysisScreen.buildRoute(
                  const AnalysisOptions.standalone(variant: Variant.standard),
                ),
              ),
            ),
            _AnalysisEntry(
              icon: Symbols.menu_book_rounded,
              title: 'Eröffnungsbuch',
              subtitle: 'Züge aus Millionen Partien',
              onTap: isOnline
                  ? () => Navigator.of(context).pushHidingTabBar(
                      OpeningExplorerScreen.buildRoute(
                        const AnalysisOptions.pgn(
                          id: StringId('standalone_opening_explorer'),
                          orientation: Side.white,
                          pgn: '',
                          isComputerAnalysisAllowed: false,
                          variant: Variant.standard,
                        ),
                      ),
                    )
                  : null,
            ),
            _AnalysisEntry(
              icon: Symbols.content_paste_rounded,
              title: 'Position laden',
              subtitle: 'FEN oder PGN einfügen',
              onTap: () => Navigator.of(context).push(ImportPgnScreen.buildRoute()),
            ),
            if (authUser != null)
              _AnalysisEntry(
                icon: Symbols.history_rounded,
                title: 'Meine Partien',
                subtitle: 'Alle Partien zum Analysieren',
                onTap: () => Navigator.of(context)
                    .push(GameHistoryScreen.buildRoute(user: authUser.user, isOnline: isOnline)),
              ),
            _AnalysisEntry(
              icon: Symbols.edit_rounded,
              title: 'Brett aufbauen',
              subtitle: 'Eine Stellung von Hand setzen',
              onTap: () => Navigator.of(context).pushHidingTabBar(
                BoardEditorScreen.buildRoute((
                  initialVariant: Variant.standard,
                  initialFen: null,
                  initialOrientation: null,
                )),
              ),
            ),
            _AnalysisEntry(
              icon: Symbols.document_scanner_rounded,
              title: 'Brett scannen',
              subtitle: 'Stellung aus einem Foto erkennen',
              onTap: () async {
                // The reader is only kept for the scan, so that its model does not stay in memory
                // for as long as this tab lives.
                final readerSubscription = ref.listenManual(boardReaderProvider, (_, _) {});
                try {
                  final board = await showBoardFromImageSheet(context, readerSubscription.read());
                  if (board == null || !context.mounted) return;
                  Navigator.of(context).pushHidingTabBar(
                    BoardEditorScreen.buildRoute((
                      initialVariant: Variant.standard,
                      initialFen: '${board.placement} w KQkq - 0 1',
                      initialOrientation: board.orientation,
                    )),
                  );
                } finally {
                  readerSubscription.close();
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// An entry of the "Analyse" tab: a card with an icon, a title and a short description.
class const _AnalysisEntry({
  required final IconData icon,
  required final String title,
  required final String subtitle,
  required final VoidCallback? onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10.0),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          enabled: onTap != null,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 6.0),
          leading: Icon(icon, size: 30, color: SchachColors.green),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          subtitle: Text(subtitle),
          trailing: const Icon(Symbols.chevron_right_rounded),
          onTap: onTap,
        ),
      ),
    );
  }
}
