import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lichess_mobile/src/constants.dart';
import 'package:lichess_mobile/src/model/schach/web_account.dart';
import 'package:lichess_mobile/src/network/http.dart';
import 'package:lichess_mobile/src/styles/schach_colors.dart';
import 'package:lichess_mobile/src/utils/navigation.dart';
import 'package:lichess_mobile/src/widgets/platform.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// The style of the "Schach" design laid over the lichess.org web pages.
const _kStyleAsset = 'assets/schach/lichess_web.css';

/// Reads the user signed in on a lichess.org page: '?' when the page is not a lichess.org site
/// page (e.g. the security check), an empty string when nobody is signed in.
const _kReadUserScript = '''
(function() {
  if (!document.getElementById('top') || !document.body) return '?';
  return document.body.dataset.user || '';
})()''';

/// Opens [path] on lichess.org, signed in with the account of the web pages if there is one.
///
/// Lichess only accepts its own signed app for a sign-in through the API, so playing with an
/// account goes through the lichess.org web pages, shown here in the "Schach" design. Pages of
/// other sites open in the browser.
class const LichessWebScreen({
  required final String title,
  required final String path,
  final String? fragment,
  final bool closeWhenSignedIn = false,
  super.key,
}) extends ConsumerStatefulWidget {
  static Route<bool> buildRoute({
    required String title,
    required String path,
    String? fragment,
    bool closeWhenSignedIn = false,
  }) {
    return buildScreenRoute<bool>(
      screen: LichessWebScreen(
        title: title,
        path: path,
        fragment: fragment,
        closeWhenSignedIn: closeWhenSignedIn,
      ),
    );
  }

  /// The sign-in page of lichess.org; the route pops with true once the user is signed in.
  static Route<bool> signInRoute() =>
      buildRoute(title: 'Anmelden', path: '/login', closeWhenSignedIn: true);

  /// Starts looking for an opponent in the lichess.org pool of [poolId] (e.g. "1+0").
  static Route<bool> poolRoute(String poolId) =>
      buildRoute(title: 'Partie', path: '/', fragment: 'pool/$poolId');

  @override
  ConsumerState<LichessWebScreen> createState() => _LichessWebScreenState();
}

class _LichessWebScreenState() extends ConsumerState<LichessWebScreen> {
  late final WebViewController _controller;
  String? _style;
  bool _loading = true;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(SchachColors.background)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: _onNavigationRequest,
          onPageStarted: (_) {
            if (mounted) setState(() => _loading = true);
          },
          onPageFinished: (_) => _onPageFinished(),
        ),
      );
    final uri = lichessUri(widget.path);
    _controller.loadRequest(widget.fragment != null ? uri.replace(fragment: widget.fragment) : uri);
  }

  bool _isAllowedHost(String host) =>
      host == kLichessHost ||
      host.endsWith('.$kLichessHost') ||
      host == 'challenges.cloudflare.com';

  NavigationDecision _onNavigationRequest(NavigationRequest request) {
    final uri = Uri.tryParse(request.url);
    if (uri == null || !uri.hasScheme || uri.scheme == 'about' || uri.scheme == 'blob') {
      return NavigationDecision.navigate;
    }
    if ((uri.scheme == 'https' || uri.scheme == 'http') && _isAllowedHost(uri.host)) {
      return NavigationDecision.navigate;
    }
    if (request.isMainFrame) {
      launchUrl(uri, mode: LaunchMode.externalApplication).ignore();
      return NavigationDecision.prevent;
    }
    return NavigationDecision.navigate;
  }

  Future<void> _onPageFinished() async {
    try {
      _style ??= await rootBundle.loadString(_kStyleAsset);
      await _controller.runJavaScript('''
(function() {
  var style = document.getElementById('schach-style');
  if (!style) {
    style = document.createElement('style');
    style.id = 'schach-style';
    (document.head || document.documentElement).appendChild(style);
  }
  style.textContent = ${_jsString(_style!)};
})()''');
    } catch (_) {
      // A page that refuses the style is still usable in the lichess.org design.
    }
    if (mounted) setState(() => _loading = false);
    await _readSignedInUser();
  }

  Future<void> _readSignedInUser() async {
    final Object result;
    try {
      result = await _controller.runJavaScriptReturningResult(_kReadUserScript);
    } catch (_) {
      return;
    }
    var name = result.toString();
    if (name.length >= 2 && name.startsWith('"') && name.endsWith('"')) {
      name = name.substring(1, name.length - 1);
    }
    if (name == '?' || !mounted) return;
    await ref.read(webAccountProvider.notifier).setUser(name);
    if (widget.closeWhenSignedIn && name.isNotEmpty && mounted && !_closing) {
      _closing = true;
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _controller.canGoBack()) {
          await _controller.goBack();
        } else {
          navigator.pop();
        }
      },
      child: PlatformScaffold(
        appBar: PlatformAppBar(
          title: Text(widget.title),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Schließen',
            onPressed: () => Navigator.of(context).pop(),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Neu laden',
              onPressed: () => _controller.reload(),
            ),
          ],
        ),
        body: Stack(
          children: [
            WebViewWidget(controller: _controller),
            if (_loading)
              const Positioned.fill(
                child: ColoredBox(
                  color: SchachColors.background,
                  child: Center(child: CircularProgressIndicator(color: SchachColors.green)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// [value] as a JavaScript string literal.
String _jsString(String value) {
  final escaped = value
      .replaceAll(r'\', r'\\')
      .replaceAll("'", r"\'")
      .replaceAll('\n', r'\n')
      .replaceAll('\r', '');
  return "'$escaped'";
}
