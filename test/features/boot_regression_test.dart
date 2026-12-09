import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/data/push_service.dart';

/// NRA-6112 round 6 (NRA-6198/6201): the round-5 boot test never
/// executed the EXACT r4 statement — reading `pushServiceProvider`,
/// which in `c366b27 evaluated `FirebaseMessaging.instance` eagerly and
/// threw `[core/no-app]` before `runApp`. This test executes that exact
/// statement: it is RED on `c366b27` (the provider throws) and GREEN on
/// the fix (the provider is lazy and guarded).
void main() {
  setUp(() {
    // No Firebase app is ever initialized in this suite — the exact
    // condition that crashed r4 on every device.
    expect(Firebase.apps, isEmpty);
  });

  test('reading pushServiceProvider never throws without Firebase', () {
    // The EXACT r4 statement: main.dart did
    //   container.read(pushServiceProvider)
    // synchronously before runApp. On c366b27 the factory evaluates
    // FirebaseMessaging.instance -> [core/no-app] -> THROWS. On the fix
    // the factory is lazy and returns normally.
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(
      () => container.read(pushServiceProvider),
      returnsNormally,
      reason: 'reading the provider must never evaluate Firebase eagerly',
    );
  });

  test('PushService.init is a no-op without Firebase (never throws)',
      () async {
    // Even calling init() must not crash: the guard returns early when
    // Firebase.apps is empty. On r4 the constructor itself evaluated
    // FirebaseMessaging.instance and threw before init() was reached.
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final service = container.read(pushServiceProvider);
    await expectLater(
      service.init(onDeepLink: (_) {}),
      completes,
      reason: 'init without Firebase must complete, never throw',
    );
  });

  test('FirebaseMessaging.instance still throws without an app (sanity)',
      () {
    // Sanity: the crash mechanism itself is real — if this ever stops
    // throwing, the guard above is protecting nothing.
    expect(
      () => FirebaseMessaging.instance,
      throwsA(isA<FirebaseException>()),
    );
  });
}
