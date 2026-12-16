import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lichess_mobile/src/model/account/account_repository.dart';
import 'package:lichess_mobile/src/model/auth/auth_controller.dart';
import 'package:lichess_mobile/src/model/message/message_repository.dart';
import 'package:lichess_mobile/src/model/schach/web_account.dart';
import 'package:lichess_mobile/src/model/team/team_providers.dart';
import 'package:lichess_mobile/src/network/connectivity.dart';
import 'package:lichess_mobile/src/styles/lichess_icons.dart';
import 'package:lichess_mobile/src/styles/styles.dart';
import 'package:lichess_mobile/src/tab_navigation.dart';
import 'package:lichess_mobile/src/utils/l10n_context.dart';
import 'package:lichess_mobile/src/view/account/account_menu.dart';
import 'package:lichess_mobile/src/view/account/profile_screen.dart';
import 'package:lichess_mobile/src/view/clock/clock_tool_screen.dart';
import 'package:lichess_mobile/src/view/message/contacts_screen.dart';
import 'package:lichess_mobile/src/view/relation/friend_screen.dart';
import 'package:lichess_mobile/src/view/settings/design_settings_screen.dart';
import 'package:lichess_mobile/src/view/settings/settings_screen.dart';
import 'package:lichess_mobile/src/view/team/team_updates_screen.dart';
import 'package:lichess_mobile/src/view/tournament/tournament_list_screen.dart';
import 'package:lichess_mobile/src/view/user/player_screen.dart';
import 'package:lichess_mobile/src/view/user/user_screen.dart';
import 'package:lichess_mobile/src/view/watch/watch_tab_screen.dart';
import 'package:lichess_mobile/src/view/web/lichess_web_screen.dart';
import 'package:lichess_mobile/src/widgets/list.dart';
import 'package:lichess_mobile/src/widgets/misc.dart';
import 'package:lichess_mobile/src/widgets/platform.dart';
import 'package:lichess_mobile/src/widgets/schach_panel.dart';
import 'package:lichess_mobile/src/widgets/settings.dart';
import 'package:lichess_mobile/src/widgets/user.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

class const MoreTabScreen({super.key}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop) {
          ref.read(currentBottomTabProvider.notifier).state = BottomTab.home;
        }
      },
      child: PlatformScaffold(
        appBar: PlatformAppBar(
          title: Text(context.l10n.more),
          centerTitle: false,
          actions: const [AccountMenuButton()],
        ),
        body: const _Body(),
      ),
    );
  }
}

class const _Body() extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOnline = ref.watch(isDeviceOnlineProvider);

    return ListTileTheme.merge(
      iconColor: Theme.of(context).colorScheme.primary,
      child: ListView(
        controller: moreScrollController,
        children: [
          const _AccountSection(),
          ListSection(
            header: const SettingsSectionTitle('Spielen & Schauen'),
            hasLeading: true,
            children: [
              ListTile(
                leading: const SchachIconBadge(
                  icon: LichessIcons.tournament_cup,
                  color: SchachBadgeColors.yellow,
                ),
                trailing: Theme.of(context).platform == TargetPlatform.iOS
                    ? const CupertinoListTileChevron()
                    : null,
                title: Text(context.l10n.arenaArenaTournaments),
                enabled: isOnline,
                onTap: () => Navigator.of(context).push(TournamentListScreen.buildRoute()),
              ),
              ListTile(
                leading: const SchachIconBadge(
                  icon: Icons.live_tv_outlined,
                  color: SchachBadgeColors.red,
                ),
                trailing: Theme.of(context).platform == TargetPlatform.iOS
                    ? const CupertinoListTileChevron()
                    : null,
                title: Text(context.l10n.watch),
                subtitle: const Text('TV, Übertragungen, Streamer'),
                onTap: () => Navigator.of(context).push(WatchTabScreen.buildRoute()),
              ),
              ListTile(
                leading: const SchachIconBadge(
                  icon: Icons.groups_3_outlined,
                  color: SchachBadgeColors.teal,
                ),
                title: Text(context.l10n.players),
                enabled: isOnline,
                trailing: Theme.of(context).platform == TargetPlatform.iOS
                    ? const CupertinoListTileChevron()
                    : null,
                onTap: () {
                  Navigator.of(context).push(PlayerScreen.buildRoute());
                },
              ),
              ListTile(
                leading: const SchachIconBadge(
                  icon: Icons.alarm_outlined,
                  color: SchachBadgeColors.orange,
                ),
                trailing: Theme.of(context).platform == TargetPlatform.iOS
                    ? const CupertinoListTileChevron()
                    : null,
                title: Text(context.l10n.clock),
                onTap: () {
                  Navigator.of(context).pushHidingTabBar(ClockToolScreen.buildRoute());
                },
              ),
            ],
          ),
          ListSection(
            header: const SettingsSectionTitle('App'),
            hasLeading: true,
            children: [
              ListTile(
                leading: const SchachIconBadge(
                  icon: Icons.brush_outlined,
                  color: SchachBadgeColors.purple,
                ),
                title: const Text('Design'),
                subtitle: const Text('Brett, Figuren, Farben'),
                trailing: Theme.of(context).platform == TargetPlatform.iOS
                    ? const CupertinoListTileChevron()
                    : null,
                onTap: () => Navigator.of(context).push(DesignSettingsScreen.buildRoute()),
              ),
              ListTile(
                leading: const SchachIconBadge(
                  icon: Icons.settings_outlined,
                  color: SchachBadgeColors.grey,
                ),
                title: Text(context.l10n.settingsSettings),
                subtitle: const Text('Töne, Partie, Konto'),
                trailing: Theme.of(context).platform == TargetPlatform.iOS
                    ? const CupertinoListTileChevron()
                    : null,
                onTap: () {
                  Navigator.of(context).push(SettingsScreen.buildRoute());
                },
              ),
              if (Theme.of(context).platform == TargetPlatform.android) ...[
                ListTile(
                  leading: PatronIcon(color: 10, size: IconTheme.of(context).size),
                  title: Text(context.l10n.patronDonate),
                  subtitle: Text(context.l10n.patronBecomePatron),
                  enabled: isOnline,
                  onTap: () {
                    launchUrl(Uri.parse('https://lichess.org/patron'));
                  },
                ),
                ListTile(
                  leading: const SchachIconBadge(
                    icon: Icons.info_outline,
                    color: SchachBadgeColors.grey,
                  ),
                  title: Text(context.l10n.about),
                  onTap: () {
                    Navigator.of(context).push(AboutScreen.buildRoute());
                  },
                ),
              ],
            ],
          ),
          Padding(
            padding: Styles.bodySectionPadding,
            child: LichessMessage(style: TextTheme.of(context).bodyMedium),
          ),
        ],
      ),
    );
  }
}

class const _AccountSection() extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOnline = ref.watch(isDeviceOnlineProvider);
    final account = ref.watch(accountProvider);
    final authUser = ref.watch(authControllerProvider);
    final kidMode = account.value?.kid ?? false;
    final unreadMessages = ref.watch(unreadMessagesProvider).value?.unread ?? 0;
    final unreadTeamUpdates = ref.watch(unreadTeamUpdatesCountProvider).value ?? 0;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;

    final user = authUser?.user;
    final webUser = user == null ? ref.watch(webAccountProvider) : null;

    return ListSection(
      header: const SettingsSectionTitle('Konto'),
      hasLeading: true,
      children: [
        if (user == null && webUser == null)
          ListTile(
            leading: const SchachIconBadge(
              icon: Icons.login_outlined,
              color: SchachBadgeColors.green,
            ),
            title: Text(context.l10n.signIn),
            subtitle: const Text('Mit deinem Lichess-Konto'),
            enabled: isOnline,
            onTap: () => Navigator.of(context).pushHidingTabBar(LichessWebScreen.signInRoute()),
          ),
        if (webUser != null) ...[
          ListTile(
            leading: const SchachIconBadge(
              icon: Icons.person_outlined,
              color: SchachBadgeColors.blue,
            ),
            title: Text(context.l10n.profile),
            subtitle: Text(webUser.name),
            trailing: isIOS ? const CupertinoListTileChevron() : null,
            enabled: isOnline,
            onTap: () => Navigator.of(context).push(UserScreen.buildRoute(webUser)),
          ),
          ListTile(
            leading: const SchachIconBadge(
              icon: Icons.logout_outlined,
              color: SchachBadgeColors.red,
            ),
            title: Text(context.l10n.logOut),
            onTap: () async {
              await WebViewCookieManager().clearCookies();
              await ref.read(webAccountProvider.notifier).setUser(null);
            },
          ),
        ],
        if (user != null) ...[
          ListTile(
            leading: const SchachIconBadge(
              icon: Icons.person_outlined,
              color: SchachBadgeColors.blue,
            ),
            title: Text(context.l10n.profile),
            trailing: isIOS ? const CupertinoListTileChevron() : null,
            enabled: isOnline,
            onTap: () {
              Navigator.of(context).push(ProfileScreen.buildRoute());
            },
          ),
          if (!kidMode) ...[
            ListTile(
              leading: Badge.count(
                isLabelVisible: unreadMessages > 0,
                count: unreadMessages,
                child: const SchachIconBadge(
                  icon: Icons.mail_outline,
                  color: SchachBadgeColors.teal,
                ),
              ),
              title: Text(context.l10n.inbox),
              trailing: isIOS ? const CupertinoListTileChevron() : null,
              enabled: isOnline,
              onTap: () {
                Navigator.of(context).push(ContactsScreen.buildRoute());
              },
            ),
            ListTile(
              leading: const SchachIconBadge(
                icon: Icons.people_outline,
                color: SchachBadgeColors.green,
              ),
              title: Text(context.l10n.friends),
              trailing: isIOS ? const CupertinoListTileChevron() : null,
              enabled: isOnline,
              onTap: () {
                Navigator.of(context).push(FriendScreen.buildRoute());
              },
            ),
            ListTile(
              leading: Badge.count(
                isLabelVisible: unreadTeamUpdates > 0,
                count: unreadTeamUpdates,
                child: const SchachIconBadge(
                  icon: Icons.groups_outlined,
                  color: SchachBadgeColors.orange,
                ),
              ),
              title: Text(context.l10n.teamTeamUpdates),
              trailing: isIOS ? const CupertinoListTileChevron() : null,
              enabled: isOnline,
              onTap: () {
                Navigator.of(context).push(TeamUpdatesScreen.buildRoute());
              },
            ),
          ],
        ],
      ],
    );
  }
}
