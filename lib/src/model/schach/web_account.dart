import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lichess_mobile/src/binding/binding.dart';
import 'package:lichess_mobile/src/model/common/id.dart';
import 'package:lichess_mobile/src/model/user/user.dart';

const _kWebUserKey = 'schach.webUser';

/// The Lichess account the user signed in with on the lichess.org web pages shown in the app.
///
/// Lichess only accepts its own signed app for a sign-in through the API, so this app plays with an
/// account through the lichess.org web pages, where a normal sign-in works. The session itself
/// lives in the cookies of the web view: this only remembers the user name, to show it in the app
/// and to load the public profile and ratings.
final webAccountProvider = NotifierProvider<WebAccountNotifier, LightUser?>(
  WebAccountNotifier.new,
  name: 'WebAccountProvider',
);

class WebAccountNotifier() extends Notifier<LightUser?> {
  @override
  LightUser? build() {
    final name = LichessBinding.instance.sharedPreferences.getString(_kWebUserKey);
    return name == null ? null : _lightUser(name);
  }

  /// Remembers the user signed in on the web pages, or forgets it with a null or empty [name].
  Future<void> setUser(String? name) async {
    final prefs = LichessBinding.instance.sharedPreferences;
    if (name == null || name.isEmpty) {
      if (state == null) return;
      await prefs.remove(_kWebUserKey);
      state = null;
    } else {
      if (state?.name == name) return;
      await prefs.setString(_kWebUserKey, name);
      state = _lightUser(name);
    }
  }
}

LightUser _lightUser(String name) => LightUser(id: UserId(name.toLowerCase()), name: name);
