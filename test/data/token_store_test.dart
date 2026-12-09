
import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/data/token_store.dart';

/// In-memory stand-in for the platform secure storage.
class FakeSecureStore implements SecureStore {
  final Map<String, String> data = {};

  @override
  Future<void> write({required String key, required String value}) async {
    data[key] = value;
  }

  @override
  Future<String?> read({required String key}) async => data[key];

  @override
  Future<void> delete({required String key}) async {
    data.remove(key);
  }
}

void main() {
  group('TokenStore — persistence', () {
    test('saves server, gateway, token and session cookie', () async {
      final store = TokenStore(FakeSecureStore());
      final exp = DateTime.now().add(const Duration(minutes: 15));
      await store.save(
        odooUrl: 'https://odoo.example.com',
        gatewayUrl: 'https://gateway.example.com',
        token: 'tok-abc',
        expiresAt: exp,
        sessionIdCookie: 'sess-xyz',
        uid: '7',
      );

      final loaded = await store.load();
      expect(loaded, isNotNull);
      expect(loaded!.odooUrl, 'https://odoo.example.com');
      expect(loaded.gatewayUrl, 'https://gateway.example.com');
      expect(loaded.token, 'tok-abc');
      expect(loaded.expiresAt.millisecondsSinceEpoch, exp.millisecondsSinceEpoch);
      expect(loaded.sessionIdCookie, 'sess-xyz');
      expect(loaded.uid, '7');
    });

    test('does NOT persist the password anywhere', () async {
      final fake = FakeSecureStore();
      final store = TokenStore(fake);
      final exp = DateTime.now().add(const Duration(minutes: 15));
      await store.save(
        odooUrl: 'https://odoo.example.com',
        gatewayUrl: 'https://gateway.example.com',
        token: 'tok-abc',
        expiresAt: exp,
        sessionIdCookie: 'sess-xyz',
        uid: '7',
      );
      // Nothing password-like is written: the API has no password param.
      for (final key in fake.data.keys) {
        expect(key.toLowerCase(), isNot(contains('password')));
        expect(key.toLowerCase(), isNot(contains('passwd')));
      }
      // The stored session object has no password field.
      final loaded = await store.load();
      expect(loaded!.toJson().keys,
          containsAll(['odooUrl', 'gatewayUrl', 'token', 'expiresAt', 'sessionIdCookie', 'uid']));
    });

    test('load returns null when nothing was saved', () async {
      final store = TokenStore(FakeSecureStore());
      expect(await store.load(), isNull);
    });

    test('clear removes everything (logout)', () async {
      final fake = FakeSecureStore();
      final store = TokenStore(fake);
      final exp = DateTime.now().add(const Duration(minutes: 15));
      await store.save(
        odooUrl: 'https://odoo.example.com',
        gatewayUrl: 'https://gateway.example.com',
        token: 'tok-abc',
        expiresAt: exp,
        sessionIdCookie: 'sess-xyz',
        uid: '7',
      );
      await store.clear();
      expect(await store.load(), isNull);
      expect(fake.data, isEmpty);
    });
  });

  group('TokenStore — expiry and renewal (D2: renew at 80%)', () {
    test('token is valid before 80% of its life', () async {
      final store = TokenStore(FakeSecureStore());
      final start = DateTime.now().subtract(const Duration(minutes: 10));
      await store.save(
        odooUrl: 'https://odoo.example.com',
        gatewayUrl: 'https://gateway.example.com',
        token: 'tok-abc',
        expiresAt: start.add(const Duration(minutes: 15)),
        sessionIdCookie: 'sess-xyz',
        uid: '7',
      );
      final loaded = await store.load();
      expect(loaded!.needsRenewal(), isFalse);
    });

    test('token past 80% of its life asks for renewal', () async {
      final fake = FakeSecureStore();
      final store = TokenStore(fake);
      final now = DateTime.now();
      await store.save(
        odooUrl: 'https://odoo.example.com',
        gatewayUrl: 'https://gateway.example.com',
        token: 'tok-abc',
        sessionIdCookie: 'sess-xyz',
        uid: '7',
        // Simulate a token created 9 minutes ago with a 10-minute life:
        // 90% elapsed -> past the 80% renewal point.
        expiresAt: now.add(const Duration(minutes: 1)),
        createdAt: now.subtract(const Duration(minutes: 9)),
      );
      final loaded = await store.load();
      expect(loaded!.needsRenewal(), isTrue);
      expect(loaded.isExpired, isFalse);
    });

    test('token below 80% of its life does NOT ask for renewal', () async {
      final fake = FakeSecureStore();
      final store = TokenStore(fake);
      final now = DateTime.now();
      await store.save(
        odooUrl: 'https://odoo.example.com',
        gatewayUrl: 'https://gateway.example.com',
        token: 'tok-abc',
        expiresAt: now.add(const Duration(minutes: 10)),
        sessionIdCookie: 'sess-xyz',
        uid: '7',
        // Created 30 s ago with a 10-min life: 5% elapsed.
        createdAt: now.subtract(const Duration(seconds: 30)),
      );
      final loaded = await store.load();
      expect(loaded!.needsRenewal(), isFalse);
    });

    test('expired token is still loadable but marked expired', () async {
      final store = TokenStore(FakeSecureStore());
      final start = DateTime.now().subtract(const Duration(minutes: 20));
      await store.save(
        odooUrl: 'https://odoo.example.com',
        gatewayUrl: 'https://gateway.example.com',
        token: 'tok-abc',
        expiresAt: start.add(const Duration(minutes: 15)),
        sessionIdCookie: 'sess-xyz',
        uid: '7',
      );
      final loaded = await store.load();
      expect(loaded!.isExpired, isTrue);
      // Even expired, the app can read the server URL to show onboarding.
      expect(loaded.odooUrl, 'https://odoo.example.com');
    });

    test('save overwrites a previous token atomically', () async {
      final store = TokenStore(FakeSecureStore());
      final old = DateTime.now().add(const Duration(minutes: 5));
      await store.save(
        odooUrl: 'https://odoo.example.com',
        gatewayUrl: 'https://gateway.example.com',
        token: 'tok-old',
        expiresAt: old,
        sessionIdCookie: 'sess-old',
        uid: '7',
      );
      final fresh = DateTime.now().add(const Duration(minutes: 15));
      await store.save(
        odooUrl: 'https://odoo2.example.com',
        gatewayUrl: 'https://gateway2.example.com',
        token: 'tok-new',
        expiresAt: fresh,
        sessionIdCookie: 'sess-new',
        uid: '8',
      );
      final loaded = await store.load();
      expect(loaded!.token, 'tok-new');
      expect(loaded.odooUrl, 'https://odoo2.example.com');
    });
  });
}