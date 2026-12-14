import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/deep_link.dart';
import 'router.dart';
import 'data/push_service.dart';
import 'providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Load the remembered server session BEFORE the first frame so the
  // onboarding gate sees the real state (CA2; NRA-6112 review).
  final container = ProviderContainer();
  await container.read(serverSessionProvider.notifier).load();

  // Cold-start deep link (CA13): a push that opened the app while it
  // was closed must land on THAT session thread, not the list.
  var initialLocation = AppRouter.initialLocationFromDeepLink(
      await readPendingDeepLink() ?? '');

  // Push handlers (CA13, D9): foreground + opened-app pushes navigate
  // the live router. Firebase init is best-effort — without a Firebase
  // config the app simply receives no push, never crashes. The whole
  // wiring is inside try/catch: NO exception may reach runApp()
  // (NRA-6112 round 5 — the synchronous read of the push provider was
  // the startup crash).
  final router = container.read(appRouterProvider);
  try {
    await container.read(pushServiceProvider).init(
          onDeepLink: (link) => router.go(switch (link) {
            SessionDeepLink(sessionId: final id) => '/sessions/$id',
            SessionListDeepLink() => '/sessions',
          }),
          gateway: container.read(gatewayClientProvider),
        );
  } catch (_) {
    // No Firebase / no permission / platform channel missing: the app
    // boots without push.
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: OdooClawApp(router: router..go(initialLocation)),
    ),
  );
}

/// Reads the deep link the platform handed to the activity (CA13).
/// Returns null when there is none or the channel is unavailable.
Future<String?> readPendingDeepLink() async {
  try {
    const channel = MethodChannel('odoooclaw/deep_link');
    final uri = await channel.invokeMethod<String>('consumePendingLink');
    if (uri == null || uri.isEmpty) return null;
    return uri;
  } catch (_) {
    return null;
  }
}