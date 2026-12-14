import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/app.dart';
import 'package:odooclaw_app/core/errors.dart';
import 'package:odooclaw_app/data/odoo_auth.dart';
import 'package:odooclaw_app/data/token_store.dart';
import 'package:odooclaw_app/providers.dart';
import 'package:odooclaw_app/router.dart';

/// Round 7 (human triage 2026-12-10, Heridia standard): the app must be
/// HTTPS-only — the platform network config blocks cleartext and the
/// onboarding form rejects non-HTTPS Odoo URLs with a clear error.
///
/// These tests compile against the CURRENT tree and fail at runtime
/// (real RED): today the config permits cleartext and an http:// URL
/// reaches the auth layer instead of being rejected.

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

/// Records whether the auth layer was touched: an http:// URL must be
/// rejected BEFORE any network call.
class _RecordingOdooAuth extends OdooAuth {
  _RecordingOdooAuth() : super(odooUrl: 'https://unused.example.com');

  int authCalls = 0;

  @override
  Future<OdooAuthResult> authenticate({
    required String login,
    required String password,
    String? db,
  }) async {
    authCalls++;
    throw const NetworkError();
  }
}

void main() {
  group('Platform network config (round 7)', () {
    test('cleartext is blocked at the platform level', () {
      final xml = File(
        'android/app/src/main/res/xml/network_security_config.xml',
      ).readAsStringSync();
      expect(xml, contains('cleartextTrafficPermitted="false"'),
          reason: 'human triage 2026-12-10: HTTPS obligatorio');
      expect(xml, isNot(contains('cleartextTrafficPermitted="true"')));
    });
  });

  group('Onboarding rejects non-HTTPS URLs (round 7)', () {
    testWidgets('an http:// URL is rejected with a clear HTTPS error and '
        'never reaches the auth layer', (tester) async {
      // Tall surface so the error line (below the Connect button in the
      // ListView) is built and visible without scrolling.
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final auth = _RecordingOdooAuth();
      final container = ProviderContainer(
        overrides: [
          secureStoreProvider.overrideWithValue(_MemorySecureStore()),
          odooAuthProvider.overrideWithValue(auth),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: OdooClawApp(
            router: AppRouter.create(initialLocation: '/onboarding'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'http://127.0.0.1:1');
      await tester.enterText(fields.at(1), 'admin');
      await tester.enterText(fields.at(2), 'secret');
      await tester.tap(find.text('Connect'));
      await tester.pumpAndSettle();

      expect(auth.authCalls, 0,
          reason: 'an http:// URL must be rejected before any network call');
      expect(
        find.textContaining('HTTPS'),
        findsOneWidget,
        reason: 'the user must see a clear HTTPS-required error',
      );
      expect(tester.takeException(), isNull);
    });
  });
}