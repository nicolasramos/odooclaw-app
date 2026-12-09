import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/app.dart';
import 'package:odooclaw_app/data/token_store.dart';
import 'package:odooclaw_app/providers.dart';

/// NRA-6112 round 5 (NRA-6194/6195/6196/6197): reading
/// [pushServiceProvider] — which evaluates `FirebaseMessaging.instance`
/// — BEFORE `runApp` crashed every device with `[core/no-app]` because
/// the app never calls `Firebase.initializeApp()`. The app must boot
/// with NO Firebase at all: the push wiring must be lazy and guarded.
///
/// NOTE (round 6, NRA-6198/6201): this test proves the app PAINTS with
/// no Firebase, but it does NOT execute the exact r4 statement (the
/// synchronous provider read) — that regression is protected by
/// `boot_regression_test.dart`, which is RED on `c366b27` (verified in
/// a worktree: `[core/no-app]` thrown from the provider) and GREEN on
/// the fix.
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
  test('FirebaseMessaging.instance throws without an initialized app', () {
    // The exact failure the reviewers reproduced: no initializeApp()
    // anywhere in the repo, so .instance throws [core/no-app].
    expect(Firebase.apps, isEmpty);
    expect(
      () => FirebaseMessaging.instance,
      throwsA(isA<FirebaseException>()),
      reason: 'the crash the reviewers found must be reproducible',
    );
  });

  testWidgets('the app boots and paints with no Firebase configured',
      (tester) async {
    final container = ProviderContainer(
      overrides: [secureStoreProvider.overrideWithValue(_Mem())],
    );
    addTearDown(container.dispose);

    // The exact sequence main() runs, minus the platform channels:
    // read the router provider (which must NOT touch Firebase) and
    // build the app.
    final router = container.read(appRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
          container: container, child: OdooClawApp(router: router)),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.pumpAndSettle();

    // No Firebase anywhere in the test environment: the app must still
    // paint the onboarding gate (CA1) instead of crashing.
    expect(tester.takeException(), isNull,
        reason: 'boot must never throw — no Firebase, no crash');
    expect(find.text('Connect with Odoo'), findsOneWidget,
        reason: 'the onboarding gate must paint on a cold start');
  });

  test('reading the providers never evaluates Firebase eagerly', () {
    final container = ProviderContainer(
      overrides: [secureStoreProvider.overrideWithValue(_Mem())],
    );
    addTearDown(container.dispose);
    expect(
      () => container.read(appRouterProvider),
      returnsNormally,
      reason: 'reading the router must never evaluate Firebase',
    );
    // The push provider must exist but must NOT be readable without a
    // guard: reading it eagerly is the crash. The app must use the
    // guarded initializer instead.
    expect(Firebase.apps, isEmpty);
  });
}
