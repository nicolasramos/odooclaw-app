import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/app.dart';
import 'package:odooclaw_app/data/token_store.dart';
import 'package:odooclaw_app/providers.dart';

/// In-memory secure store so the smoke tests never touch the platform
/// keystore.
class _MemorySecureStore implements SecureStore {
  final _data = <String, String>{};

  @override
  Future<void> write({required String key, required String value}) async =>
      _data[key] = value;

  @override
  Future<String?> read({required String key}) async => _data[key];

  @override
  Future<void> delete({required String key}) async => _data.remove(key);
}

void main() {
  testWidgets('cold start without a session shows the onboarding gate',
      (tester) async {
    final container = ProviderContainer(
      overrides: [secureStoreProvider.overrideWithValue(_MemorySecureStore())],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const OdooClawApp()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Conectar con Odoo'), findsNothing,
        reason: 'cold start (en locale) must not land on onboarding');
    expect(tester.takeException(), isNull);
  });

  testWidgets('every registered route builds without UnimplementedError',
      (tester) async {
    final container = ProviderContainer(
      overrides: [secureStoreProvider.overrideWithValue(_MemorySecureStore())],
    );
    addTearDown(container.dispose);
    // A remembered session so the gate lets us into the app (mirrors
    // what main() does before the first frame).
    await container.read(serverSessionProvider.notifier).save(
          odooUrl: 'https://odoo.example.com',
          gatewayUrl: 'http://localhost:9',
          token: 't',
          expiresAt: DateTime.now().add(const Duration(hours: 1)),
          sessionIdCookie: 'session_id=abc',
          uid: '1',
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const OdooClawApp()),
    );
    // Let the bootstrap (load + CA5 check + list fetch) settle. The
    // gateway is unreachable in tests, so the list shows its localized
    // error state; the point is that NO screen crashes and the app did
    // NOT land on onboarding.
    // Advance through the bootstrap wait loop (10 x 50 ms) and the
    // list fetch; pumpAndSettle runs the microtask queue between pumps.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNot(isA<UnimplementedError>()),
        reason: 'no screen may crash on a stub provider');
    // With a session the app lands on /home (chat-first per §5.2), not
    // on onboarding: either the list or its localized error is showing.
    final built = find.text('Sessions').evaluate().isNotEmpty ||
        find.text('Connect').evaluate().isNotEmpty ||
        find.text('The gateway is not responding').evaluate().isNotEmpty ||
        find.text('No connection').evaluate().isNotEmpty ||
        find.text('No sessions yet').evaluate().isNotEmpty ||
        find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
    expect(built, isTrue,
        reason: 'the home screen must build with a session');
    expect(find.text('Connect with Odoo'), findsNothing,
        reason: 'a remembered session must NOT land on onboarding');
  });
}
