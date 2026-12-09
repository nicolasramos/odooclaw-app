import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_router/go_router.dart';

import 'l10n/app_localizations.dart';
import 'router.dart';

/// Root widget: MaterialApp wired to the router and localizations (D10).
class OdooClawApp extends ConsumerStatefulWidget {
  const OdooClawApp({super.key});

  @override
  ConsumerState<OdooClawApp> createState() => _OdooClawAppState();
}

class _OdooClawAppState extends ConsumerState<OdooClawApp> {
  /// One router per app instance (NRA-6166 round 2).
  late final GoRouter _router = AppRouter.create();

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