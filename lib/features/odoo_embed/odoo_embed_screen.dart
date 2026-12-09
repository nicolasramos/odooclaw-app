import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/navigation_allowlist.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';

/// Odoo embebido (spec §5.6, D6, CA11).
///
/// La sesión de Odoo se siembra con la cookie `session_id` antes de la
/// primera carga: el usuario entra ya autenticado, sin segundo login.
///
/// Spike D6: si la cookie no se aplica en Android (o Odoo la rechaza por
/// SameSite/dominio), la alternativa es un `GET /odooclaw/app/web-login?token=`
/// de un solo uso. La primera se mide aquí; la segunda NO se construye
/// hasta que la primera falle.
class OdooEmbedScreen extends ConsumerStatefulWidget {
  const OdooEmbedScreen({
    super.key,
    required this.sessionId,
    this.recordModel,
    this.recordResId,
  });

  final String sessionId;

  /// CA7 (NRA-6166 round 2): when set, the webview opens straight on
  /// this Odoo record instead of the session root.
  final String? recordModel;
  final int? recordResId;

  @override
  ConsumerState<OdooEmbedScreen> createState() => _OdooEmbedScreenState();
}

class _OdooEmbedScreenState extends ConsumerState<OdooEmbedScreen> {
  @override
  Widget build(BuildContext context) {
    final session = ref.watch(serverSessionProvider);
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.odoo)),
      body: switch (session) {
        null => Center(child: Text(l10n.noSessionAvailable)),
        final s => OdooWebView(
            odooUrl: s.odooUrl,
            sessionCookie: s.sessionIdCookie,
            recordModel: widget.recordModel,
            recordResId: widget.recordResId,
          ),
      },
    );
  }
}

/// WebView with the Odoo session cookie seeded (D6).
class OdooWebView extends StatefulWidget {
  const OdooWebView({
    super.key,
    required this.odooUrl,
    required this.sessionCookie,
    this.recordModel,
    this.recordResId,
  });

  final String odooUrl;
  final String sessionCookie;
  final String? recordModel;
  final int? recordResId;

  @override
  State<OdooWebView> createState() => _OdooWebViewState();
}

class _OdooWebViewState extends State<OdooWebView> {
  late final WebViewController _controller;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController();
    _seedCookieAndLoad();
  }

  /// Seeds the `session_id` cookie BEFORE the first load (D6), then
  /// navigates to the client's Odoo. If the cookie is rejected, the
  /// fallback is the one-shot web-login endpoint — not built yet.
  Future<void> _seedCookieAndLoad() async {
    final uri = Uri.parse(widget.odooUrl);
    final cookie = _parseCookie(widget.sessionCookie);
    if (cookie != null) {
      await WebViewCookieManager().setCookie(
        WebViewCookie(
          name: cookie.$1,
          value: cookie.$2,
          domain: uri.host,
          path: '/',
        ),
      );
    }
    await _controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    await _controller.setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: (request) {
          // Keep the user inside the client's Odoo: exact scheme+host
          // match (NRA-6112 review — prefix matching was bypassable).
          if (isAllowedOdooNavigation(request.url, widget.odooUrl)) {
            return NavigationDecision.navigate;
          }
          return NavigationDecision.prevent;
        },
      ),
    );
    await _controller.loadRequest(_initialUri(uri));
    if (mounted) setState(() => _ready = true);
  }

  /// The Odoo record URL when a record context was passed (CA7), else
  /// the session root. The embedded Odoo session is seeded, so the user
  /// lands authenticated directly on the record.
  Uri _initialUri(Uri root) {
    final model = widget.recordModel;
    final resId = widget.recordResId;
    if (model == null || resId == null || resId == 0) return root;
    return root.replace(
      path: '${root.path}#id=${Uri.encodeComponent(model)},$resId',
    );
  }

  /// Parses `name=value` from a cookie header string.
  (String, String)? _parseCookie(String cookieHeader) {
    final parts = cookieHeader.split('=');
    if (parts.length != 2) return null;
    return (parts[0].trim(), parts[1].trim());
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Center(child: CircularProgressIndicator());
    return WebViewWidget(controller: _controller);
  }
}