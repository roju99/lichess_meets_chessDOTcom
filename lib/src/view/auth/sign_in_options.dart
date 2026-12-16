import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lichess_mobile/src/tab_navigation.dart';
import 'package:lichess_mobile/src/view/web/lichess_web_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the sign-in page of lichess.org.
///
/// Lichess only accepts its own signed app for a sign-in through the API (the browser flow and the
/// email login code both end in a declined token), so this app signs in on the lichess.org web
/// pages, which then serve to play with the account: see [LichessWebScreen].
Future<void> showSignInOptions(BuildContext context, WidgetRef ref) {
  return Navigator.of(context).pushHidingTabBar(LichessWebScreen.signInRoute());
}
