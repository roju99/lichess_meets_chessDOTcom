import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lichess_mobile/src/model/account/account_repository.dart';
import 'package:lichess_mobile/src/model/auth/auth_controller.dart';
import 'package:lichess_mobile/src/model/common/chess.dart';
import 'package:lichess_mobile/src/model/common/perf.dart';
import 'package:lichess_mobile/src/model/common/time_increment.dart';
import 'package:lichess_mobile/src/model/lobby/game_seek.dart';
import 'package:lichess_mobile/src/model/schach/web_account.dart';
import 'package:lichess_mobile/src/model/user/user_repository_providers.dart';
import 'package:lichess_mobile/src/network/connectivity.dart';
import 'package:lichess_mobile/src/styles/schach_colors.dart';
import 'package:lichess_mobile/src/tab_navigation.dart';
import 'package:lichess_mobile/src/utils/l10n_context.dart';
import 'package:lichess_mobile/src/utils/navigation.dart';
import 'package:lichess_mobile/src/view/game/game_screen.dart';
import 'package:lichess_mobile/src/view/game/game_screen_providers.dart';
import 'package:lichess_mobile/src/view/offline_computer/offline_computer_game_screen.dart';
import 'package:lichess_mobile/src/view/over_the_board/over_the_board_screen.dart';
import 'package:lichess_mobile/src/view/play/correspondence_challenges_screen.dart';
import 'package:lichess_mobile/src/view/play/create_challenge_bottom_sheet.dart';
import 'package:lichess_mobile/src/view/play/playban.dart';
import 'package:lichess_mobile/src/view/web/lichess_web_screen.dart';
import 'package:lichess_mobile/src/widgets/adaptive_bottom_sheet.dart';
import 'package:lichess_mobile/src/widgets/platform.dart';
import 'package:lichess_mobile/src/widgets/schach_button.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

/// The time controls offered on the "Neue Partie" screen, in the order of the design.
const _kTimeControls = [
  TimeIncrement(60, 0),
  TimeIncrement(120, 1),
  TimeIncrement(180, 0),
  TimeIncrement(180, 2),
  TimeIncrement(300, 0),
  TimeIncrement(600, 0),
  TimeIncrement(900, 10),
  TimeIncrement(1800, 0),
];

/// The "Neue Partie" screen of the "Schach" design, opened by the "Spielen" button: a choice of
/// time control grouped by speed, a big "Partie starten" button, and the other opponents below.
class const NewGameScreen({super.key}) extends ConsumerStatefulWidget {
  static Route<dynamic> buildRoute() {
    return buildScreenRoute(screen: const NewGameScreen());
  }

  @override
  ConsumerState<NewGameScreen> createState() => _NewGameScreenState();
}

class _NewGameScreenState() extends ConsumerState<NewGameScreen> {
  TimeIncrement _selected = const TimeIncrement(300, 0);

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountProvider).value;
    final authUser = ref.watch(authControllerProvider);
    // Signed in on the lichess.org web pages: games with the account are played there.
    final webUser = authUser == null ? ref.watch(webAccountProvider) : null;
    final webPerfs = webUser != null ? ref.watch(userProvider(webUser.id)).value?.perfs : null;
    final isOnline = ref.watch(lichessConnectionStatusProvider) == LichessConnectionStatus.online;
    final speed = _selected.speed;
    final perf = Perf.fromVariantAndSpeed(Variant.standard, speed);
    final rating = account?.perfs[perf]?.rating ?? webPerfs?[perf]?.rating;
    final minutes = _selected.time ~/ 60;
    final textTheme = TextTheme.of(context);

    return PlatformScaffold(
      appBar: const PlatformAppBar(title: Text('Neue Partie')),
      body: ListView(
        padding: const EdgeInsets.all(16.0).add(MediaQuery.paddingOf(context)),
        children: [
          if (account?.playban != null) ...[
            PlaybanMessage(playban: account!.playban!),
            const SizedBox(height: 16),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  const Icon(Symbols.timer_rounded, size: 36, color: SchachColors.green),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${minutes > 0 ? '$minutes Minuten' : _selected.display}'
                          '${_selected.increment > 0 ? ' + ${_selected.increment} s' : ''}'
                          ' · ${speed.label(context.l10n)}',
                          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          authUser == null && webUser == null
                              ? 'Ohne Anmeldung · ungewertet'
                              : '${webUser != null ? '${webUser.name} · ' : ''}'
                                    'Deine Wertung ${rating ?? '?'} · gewertet',
                          style: textTheme.bodyMedium?.copyWith(color: SchachColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (authUser == null && webUser == null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                icon: const Icon(Symbols.login_rounded),
                label: const Text('Anmelden für gewertete Partien'),
                onPressed: isOnline
                    ? () => Navigator.of(context).pushHidingTabBar(LichessWebScreen.signInRoute())
                    : null,
              ),
            ),
          const SizedBox(height: 20),
          Text('Bedenkzeit', style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.6,
            children: [
              for (final tc in _kTimeControls)
                _TimeControlTile(
                  title: tc.display,
                  subtitle: tc.speed.label(context.l10n),
                  selected: tc == _selected,
                  onTap: () => setState(() => _selected = tc),
                ),
              _TimeControlTile(
                title: '1 Tag',
                subtitle: context.l10n.correspondence,
                selected: false,
                onTap: isOnline
                    ? () =>
                          Navigator.of(context)
                              .pushHidingTabBar(CorrespondenceChallengesScreen.buildRoute())
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 20),
          SchachBigButton(
            label: 'Partie starten',
            onPressed: isOnline && account?.playban == null
                ? () => Navigator.of(context).pushHidingTabBar(
                    webUser != null
                        ? LichessWebScreen.poolRoute(
                            '${_selected.time ~/ 60}+${_selected.increment}',
                          )
                        : GameScreen.buildRoute(
                            source: LobbySource(GameSeek.fastPairing(_selected, authUser)),
                          ),
                  )
                : null,
          ),
          const SizedBox(height: 24),
          Text(
            'Andere Gegner',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Symbols.person_add_rounded, color: SchachColors.green),
                  title: const Text('Gegen einen Freund'),
                  subtitle: const Text('Herausforderung senden'),
                  trailing: const Icon(Symbols.chevron_right_rounded),
                  enabled: isOnline,
                  onTap: () => webUser != null
                      ? Navigator.of(context).pushHidingTabBar(
                          LichessWebScreen.buildRoute(
                            title: 'Gegen einen Freund',
                            path: '/',
                            fragment: 'friend',
                          ),
                        )
                      : showAdaptiveBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          useRootNavigator: true,
                          builder: (_) =>
                              CreateChallengeBottomSheet(navigator: Navigator.of(context)),
                        ),
                ),
                ListTile(
                  leading: const Icon(Symbols.memory_rounded, color: SchachColors.green),
                  title: const Text('Gegen den Computer'),
                  subtitle: const Text('Stockfish, auch offline'),
                  trailing: const Icon(Symbols.chevron_right_rounded),
                  onTap: () =>
                      Navigator.of(context)
                          .pushHidingTabBar(OfflineComputerGameScreen.buildRoute()),
                ),
                ListTile(
                  leading: const Icon(Symbols.table_restaurant_rounded, color: SchachColors.green),
                  title: Text(context.l10n.mobileOverTheBoard),
                  subtitle: const Text('Zu zweit an einem Gerät'),
                  trailing: const Icon(Symbols.chevron_right_rounded),
                  onTap: () =>
                      Navigator.of(context).pushHidingTabBar(OverTheBoardScreen.buildRoute()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A time control tile of the "Neue Partie" screen.
class const _TimeControlTile({
  required final String title,
  required final String subtitle,
  required final bool selected,
  required final VoidCallback? onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(8));
    return Opacity(
      opacity: onTap != null ? 1.0 : 0.5,
      child: Material(
        color: selected ? SchachColors.green.withValues(alpha: 0.22) : SchachColors.card,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                  color: selected ? Colors.white : SchachColors.text,
                ),
              ),
              Text(
                subtitle,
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
    );
  }
}
