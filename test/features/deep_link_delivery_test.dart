import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/app.dart';
import 'package:odooclaw_app/data/token_store.dart';
import 'package:odooclaw_app/providers.dart';
import 'package:odooclaw_app/router.dart';

class _Mem implements SecureStore {
  final _d = <String, String>{};
  @override
  Future<void> write({required String key, required String value}) async =>
      _d[key] = value;
  @override
  Future<String?> read({required String key}) async => _d[key];
  @override
  Future<void> delete({required String key}) async => _d.remove(key);
}

void main() {
  group('Deep-link delivery into the running app (CA13, NRA E2E round 3)', () {
    testWidgets('a deep link navigates the live router to that session',
        (tester) async {
      final container = ProviderContainer(
        overrides: [secureStoreProvider.overrideWithValue(_Mem())],
      );
      addTearDown(container.dispose);
      await container.read(serverSessionProvider.notifier).save(
            odooUrl: 'https://odoo.example.com',
            gatewayUrl: 'http://localhost:9',
            token: 't',
            expiresAt: DateTime.now().add(const Duration(hours: 1)),
            sessionIdCookie: 'session_id=abc',
            uid: '1',
          );

      // The app must use the SAME router the test drives (the app
      // accepts an injected router; the provider's is the live one).
      final router = container.read(appRouterProvider);
      await tester.pumpWidget(
        UncontrolledProviderScope(
            container: container, child: OdooClawApp(router: router)),
      );
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.pumpAndSettle();

      // The app must be past onboarding (session remembered).
      expect(find.text('Connect with Odoo'), findsNothing);

      // A push/deep-link handler fires while the app is running:
      // the router must navigate to THAT session thread.
      router.go('/sessions/deep-linked-session');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      // The chat screen for that session is showing. With the gateway
      // unreachable the controller ends in ChatError with a Retry
      // button — the route itself is what matters.
      final router2 = container.read(appRouterProvider);
      final loc = router2.routerDelegate.currentConfiguration.matches
          .map((m) => m.matchedLocation)
          .lastOrNull;
      expect(loc, '/sessions/deep-linked-session',
          reason: 'the router must be on the pushed session thread');
    });

    testWidgets('initial deep link opens the session on cold start',
        (tester) async {
      final container = ProviderContainer(
        overrides: [secureStoreProvider.overrideWithValue(_Mem())],
      );
      addTearDown(container.dispose);
      await container.read(serverSessionProvider.notifier).save(
            odooUrl: 'https://odoo.example.com',
            gatewayUrl: 'http://localhost:9',
            token: 't',
            expiresAt: DateTime.now().add(const Duration(hours: 1)),
            sessionIdCookie: 'session_id=abc',
            uid: '1',
          );

      final router = AppRouter.create(
        initialLocation: AppRouter.initialLocationFromDeepLink(
            'odoooclaw://session/cold-start-session'),
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
            container: container, child: OdooClawApp(router: router)),
      );
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.pumpAndSettle();

      final loc = router.routerDelegate.currentConfiguration.matches
          .map((m) => m.matchedLocation)
          .lastOrNull;
      expect(loc, '/sessions/cold-start-session',
          reason: 'cold start with a push must open THAT thread (CA13)');
    });
  });
}
