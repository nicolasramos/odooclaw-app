import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/core/errors.dart';
import 'package:odooclaw_app/data/odoo_auth.dart';
import 'package:odooclaw_app/data/token_store.dart';
import 'package:odooclaw_app/providers.dart';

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

/// An OdooAuth whose bootstrap fails with UnauthorizedError (dead cookie).
class _DeadCookieAuth extends OdooAuth {
  _DeadCookieAuth() : super(odooUrl: 'https://odoo.example.com');

  @override
  Future<Map<String, dynamic>> bootstrap({
    required String cookie,
    String? db,
  }) async {
    throw const UnauthorizedError();
  }
}

/// An OdooAuth whose bootstrap succeeds with a fresh token.
class _FreshCookieAuth extends OdooAuth {
  _FreshCookieAuth() : super(odooUrl: 'https://odoo.example.com');

  @override
  Future<Map<String, dynamic>> bootstrap({
    required String cookie,
    String? db,
  }) async {
    return {
      'gateway_url': 'http://gw2',
      'token': 'fresh-token',
      'expires_at':
          DateTime.now().add(const Duration(minutes: 15)).toUtc().toIso8601String(),
      'user_id': '7',
    };
  }
}

void main() {
  group('CA5 recovery loop (NRA-6168 round 2)', () {
    test('401 -> one silent bootstrap renewal succeeds', () async {
      final store = _MemorySecureStore();
      final tokenStore = TokenStore(store);
      await tokenStore.save(
        odooUrl: 'https://odoo.example.com',
        gatewayUrl: 'http://gw',
        token: 'stale',
        expiresAt: DateTime.now().add(const Duration(minutes: 1)),
        sessionIdCookie: 'session_id=alive',
        uid: '7',
      );

      ServerSession? pushed;
      var signedOut = false;
      final recovery = SessionRecovery(
        tokenStore: tokenStore,
        odooAuth: _FreshCookieAuth(),
        onSession: (s) => pushed = s,
        onSignedOut: () => signedOut = true,
      );

      final renewed = await recovery.renew();
      expect(renewed, isTrue);
      expect(signedOut, isFalse);
      expect(pushed?.token, 'fresh-token');
      expect(pushed?.gatewayUrl, 'http://gw2');
    });

    test('dead cookie -> session cleared and user asked to sign in', () async {
      final store = _MemorySecureStore();
      final tokenStore = TokenStore(store);
      await tokenStore.save(
        odooUrl: 'https://odoo.example.com',
        gatewayUrl: 'http://gw',
        token: 'stale',
        expiresAt: DateTime.now().add(const Duration(minutes: 1)),
        sessionIdCookie: 'session_id=dead',
        uid: '7',
      );

      ServerSession? pushed;
      var signedOut = false;
      final recovery = SessionRecovery(
        tokenStore: tokenStore,
        odooAuth: _DeadCookieAuth(),
        onSession: (s) => pushed = s,
        onSignedOut: () => signedOut = true,
      );

      final renewed = await recovery.renew();
      expect(renewed, isFalse);
      expect(signedOut, isTrue);
      expect(pushed, isNull);
      expect(await tokenStore.load(), isNull,
          reason: 'the dead session must not be kept (CA5: ask password)');
    });
  });
}
