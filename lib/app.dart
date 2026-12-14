import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_router/go_router.dart';

import 'core/deep_link.dart';
import 'l10n/app_localizations.dart';
import 'router.dart';

/// Root widget: MaterialApp wired to the router and localizations (D10).
///
/// [router] may be injected (tests, cold-start deep links — CA13); by
/// default the app uses the per-container [appRouterProvider].
class OdooClawApp extends ConsumerStatefulWidget {
  const OdooClawApp({super.key, this.router});

  final GoRouter? router;

  @override
  ConsumerState<OdooClawApp> createState() => _OdooClawAppState();
}

class _OdooClawAppState extends ConsumerState<OdooClawApp> {
  /// One router per app instance (NRA-6166 round 2), or the injected one.
  late final GoRouter _router = widget.router ?? AppRouter.create();

  @override
  void initState() {
    super.initState();
    // Warm-start deep links (CA13): the platform delivers odoooclaw://
    // URIs through the channel; navigate the live router to that thread.
    const channel = MethodChannel('odoooclaw/deep_link');
    channel.setMethodCallHandler((call) async {
      if (call.method == 'onDeepLink' && call.arguments is String) {
        final link = parseDeepLink(call.arguments as String);
        _router.go(switch (link) {
          SessionDeepLink(sessionId: final id) => '/sessions/$id',
          SessionListDeepLink() => '/sessions',
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'OdooClaw',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1A73E8)),
        useMaterial3: true,
      ),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: _router,
    );
  }
}