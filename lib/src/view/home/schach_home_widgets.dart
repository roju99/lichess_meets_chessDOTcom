import 'package:dartchess/dartchess.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lichess_mobile/src/model/account/account_repository.dart';
import 'package:lichess_mobile/src/model/common/perf.dart';
import 'package:lichess_mobile/src/model/game/exported_game.dart';
import 'package:lichess_mobile/src/model/lobby/lobby_numbers.dart';
import 'package:lichess_mobile/src/model/puzzle/puzzle_angle.dart';
import 'package:lichess_mobile/src/model/puzzle/puzzle_theme.dart';
import 'package:lichess_mobile/src/model/schach/schach_progress.dart';
import 'package:lichess_mobile/src/model/schach/web_account.dart';
import 'package:lichess_mobile/src/model/user/user_repository_providers.dart';
import 'package:lichess_mobile/src/network/connectivity.dart';
import 'package:lichess_mobile/src/styles/icon_extensions.dart';
import 'package:lichess_mobile/src/styles/schach_colors.dart';
import 'package:lichess_mobile/src/tab_navigation.dart';
import 'package:lichess_mobile/src/utils/l10n.dart';
import 'package:lichess_mobile/src/utils/l10n_context.dart';
import 'package:lichess_mobile/src/view/game/game_common_widgets.dart';
import 'package:lichess_mobile/src/view/offline_computer/offline_computer_game_screen.dart';
import 'package:lichess_mobile/src/view/puzzle/puzzle_screen.dart';
import 'package:lichess_mobile/src/view/user/game_history_screen.dart';
import 'package:lichess_mobile/src/widgets/board_thumbnail.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

/// The app name of the "Schach" design, with "by Lichess" in small letters below it.
class const SchachAppTitle() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Schach',
          style: TextStyle(
            fontFamily: 'Nunito',
            fontWeight: FontWeight.w800,
            fontSize: 22,
            height: 1.0,
            letterSpacing: -0.3,
            color: Colors.white,
          ),
        ),
        SizedBox(height: 2),
        Text(
          'by Lichess',
          style: TextStyle(
            fontFamily: 'Nunito',
            fontWeight: FontWeight.w600,
            fontSize: 11,
            height: 1.0,
            color: SchachColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

/// The left of the home header: the streak of days with a solved puzzle, and below it the number of
/// players online on Lichess.
class const SchachStreakAndOnline() extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streak = ref.watch(schachProgressProvider).currentStreak(DateTime.now());
    final isOnline = ref.watch(isDeviceOnlineProvider);
    final numbers = isOnline ? ref.watch(lobbyNumbersProvider) : null;
    return Padding(
      padding: const EdgeInsets.only(left: 16.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Symbols.local_fire_department_rounded,
                size: 18,
                color: SchachColors.orange,
              ),
              const SizedBox(width: 3),
              Text(
                '$streak',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: SchachColors.orange,
                ),
              ),
            ],
          ),
          if (numbers != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const DecoratedBox(
                  decoration: BoxDecoration(color: Color(0xFF6FBF4A), shape: BoxShape.circle),
                  child: SizedBox(width: 6, height: 6),
                ),
                const SizedBox(width: 4),
                Text(
                  '${_formatThousands(numbers.nbPlayers)} online',
                  maxLines: 1,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                    color: SchachColors.textMuted,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

String _formatThousands(int n) {
  final s = n.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buffer.write('.');
    buffer.write(s[i]);
  }
  return buffer.toString();
}

/// A title of a section of the home screen, with an optional link on the right.
class const SchachSectionTitle(
  final String title, {
  final String? linkLabel,
  final VoidCallback? onLinkTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ),
          if (linkLabel != null)
            GestureDetector(
              onTap: onLinkTap,
              child: Text(
                linkLabel!,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: SchachColors.textSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The carousel of big cards at the top of the home screen: puzzles, daily puzzle, analysis,
/// computer game and the next lesson.
class const HomeCardCarousel() extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(schachProgressProvider);
    final now = DateTime.now();
    final account = ref.watch(accountProvider).value;
    final puzzleRating = account?.perfs[Perf.puzzle]?.rating;
    final isOnline = ref.watch(isDeviceOnlineProvider);
    final todaySolved = progress.solvedToday(now);

    return SizedBox(
      height: 156,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          _HomeCard(
            width: 262,
            icon: Symbols.extension_rounded,
            iconColor: SchachColors.green,
            title: 'Puzzles',
            onTap: () => ref.read(currentBottomTabProvider.notifier).state = BottomTab.puzzles,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        puzzleRating != null ? 'Wertung $puzzleRating' : 'Tagesziel',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: Color(0xFFD9D5CC),
                        ),
                      ),
                    ),
                    Text(
                      'Serie ${progress.currentStreak(now)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: SchachColors.orange,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SchachProgressBar(
                  value: progress.dailyGoal > 0 ? todaySolved / progress.dailyGoal : 0,
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: SchachSmallButton(
                    label: 'Lösen',
                    onPressed: isOnline
                        ? () => Navigator.of(context).pushHidingTabBar(
                            PuzzleScreen.buildRoute(angle: const PuzzleTheme(PuzzleThemeKey.mix)),
                          )
                        : null,
                  ),
                ),
              ],
            ),
          ),
          _HomeCard(
            width: 200,
            icon: Symbols.query_stats_rounded,
            iconColor: const Color(0xFF5FA8D3),
            title: 'Analyse',
            onTap: () => ref.read(currentBottomTabProvider.notifier).state = BottomTab.analysis,
            child: const Text(
              'Letzte Partie mit Stockfish prüfen',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: SchachColors.textSecondary,
              ),
            ),
          ),
          _HomeCard(
            width: 200,
            icon: Symbols.memory_rounded,
            iconColor: SchachColors.orange,
            title: 'Computer',
            onTap: () =>
                Navigator.of(context).pushHidingTabBar(OfflineComputerGameScreen.buildRoute()),
            child: const Text(
              'Gegen Stockfish spielen, auch offline',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: SchachColors.textSecondary,
              ),
            ),
          ),
          _HomeCard(
            width: 200,
            icon: Symbols.school_rounded,
            iconColor: const Color(0xFFA98BE8),
            title: 'Lernen',
            onTap: () => ref.read(currentBottomTabProvider.notifier).state = BottomTab.learn,
            child: const Text(
              'Nächste Lektion auf deinem Lernpfad',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: SchachColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class const _HomeCard({
  required final double width,
  required final IconData icon,
  required final Color iconColor,
  required final String title,
  required final Widget child,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 12.0),
      child: SizedBox(
        width: width,
        child: Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(icon, size: 28, color: iconColor),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22),
                        ),
                      ),
                    ],
                  ),
                  child,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A thin progress bar of the "Schach" design (daily goal, path to the next step).
class const SchachProgressBar({
  required final double value,
  final Color color = const Color(0xFFF6C94A),
  final double height = 10,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(4)),
      child: SizedBox(
        height: height,
        child: LinearProgressIndicator(
          value: value.clamp(0.0, 1.0),
          color: color,
          backgroundColor: const Color(0xFF4A463F),
        ),
      ),
    );
  }
}

/// The small green button of the cards ("Lösen"), with the same raised edge as the big button.
class const SchachSmallButton({required final String label, required final VoidCallback? onPressed})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onPressed != null ? 1 : 0.5,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: SchachColors.green,
          borderRadius: BorderRadius.all(Radius.circular(6)),
          boxShadow: [BoxShadow(color: SchachColors.greenEdge, offset: Offset(0, 3))],
        ),
        child: InkWell(
          onTap: onPressed,
          borderRadius: const BorderRadius.all(Radius.circular(6)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Deine Partien": the last games as board thumbnails, each with the opponent and the date.
class const YourGamesStrip({required final AsyncValue<IList<LightExportedGameWithPov>> recentGames})
    extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final games = recentGames.value;
    if (games == null || games.isEmpty) return const SizedBox.shrink();
    final isOnline = ref.watch(isDeviceOnlineProvider);
    const size = 172.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SchachSectionTitle(
          'Deine Partien',
          linkLabel: 'Alle ansehen',
          onLinkTap: () =>
              Navigator.of(context).push(GameHistoryScreen.buildRoute(isOnline: isOnline)),
        ),
        SizedBox(
          height: size + 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final item in games.take(10))
                Padding(
                  padding: const EdgeInsets.only(right: 12.0),
                  child: SizedBox(
                    width: size,
                    child: Builder(
                      builder: (context) {
                        final game = item.game;
                        final opponent = item.pov == Side.white ? game.black : game.white;
                        final result = game.winner == null
                            ? 'Remis'
                            : game.winner == item.pov
                            ? 'Gewonnen'
                            : 'Verloren';
                        return GestureDetector(
                          onTap: () => openGameScreen(
                            context,
                            game: game,
                            orientation: item.pov,
                            loadingFen: game.lastFen,
                            loadingLastMove: game.lastMove,
                            lastMoveAt: game.lastMoveAt,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              BoardThumbnail(
                                size: size,
                                orientation: item.pov,
                                fen: game.lastFen ?? kInitialFEN,
                                lastMove: game.lastMove,
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  if (opponent.user?.title != null) ...[
                                    Text(
                                      opponent.user!.title!,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                        color: Color(0xFFE5A443),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  Flexible(
                                    child: Text(
                                      opponent.displayName(context.l10n),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '$result · ${relativeDate(context.l10n, game.lastMoveAt)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: SchachColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// "Bewertungen": the ratings of the account in rapid, blitz, correspondence and puzzles.
class const SchachRatingTiles() extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(accountProvider).value;
    // Without an API sign-in, the public ratings of the account signed in on the web pages.
    final webUser = account == null ? ref.watch(webAccountProvider) : null;
    final perfs =
        account?.perfs ??
        (webUser != null ? ref.watch(userProvider(webUser.id)).value?.perfs : null);
    if (perfs == null) return const SizedBox.shrink();
    final tiles = [
      (Perf.rapid, const Color(0xFF6FBF4A)),
      (Perf.blitz, const Color(0xFFF5C032)),
      (Perf.correspondence, const Color(0xFF5FA8D3)),
      (Perf.puzzle, const Color(0xFFF0843C)),
    ].where((t) => perfs[t.$1] != null).toList();
    if (tiles.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SchachSectionTitle('Bewertungen'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final (i, (perf, color)) in tiles.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                      child: Column(
                        children: [
                          Icon(perf.icon, size: 28, color: color),
                          const SizedBox(height: 4),
                          Text(
                            '${perfs[perf]!.rating}',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22),
                          ),
                          Text(
                            perf.shortTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: SchachColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
