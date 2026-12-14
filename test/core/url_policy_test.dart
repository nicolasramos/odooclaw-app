import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/core/errors.dart';
import 'package:odooclaw_app/core/url_policy.dart';
import 'package:odooclaw_app/data/odoo_auth.dart';
import 'package:odooclaw_app/data/token_store.dart';
import 'package:odooclaw_app/features/onboarding/onboarding_controller.dart';

/// Round 7 (human triage 2026-12-10): HTTPS-only policy for the Odoo URL
/// typed at onboarding. The client's Odoo host is learned at runtime
/// (CA1), so the app cannot whitelist hosts statically — it refuses every
/// non-HTTPS URL instead, which is what lets the platform network config
/// block cleartext globally.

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

class _FakeOdooAuth extends OdooAuth {
  _FakeOdooAuth() : super(odooUrl: 'https://odoo.example.com');

  int authCalls = 0;
  int bootstrapCalls = 0;

  @override
  Future<OdooAuthResult> authenticate({
    required String login,
    required String password,
    String? db,
  }) async {
    authCalls++;
    return const OdooAuthResult(uid: 2, sessionId: 'sess-abc', db: 'odoo18');
  }

  @override
  Future<Map<String, dynamic>> bootstrap({
    required String cookie,
    String? db,
  }) async {
    bootstrapCalls++;
    return {
      'gateway_url': 'https://gateway.example.com',
      'token': 'tok',
      'expires_at': DateTime.now()
          .add(const Duration(hours: 1))
          .toIso8601String(),
      'user_id': '2',
    };
  }
}

void main() {
  group('isSecureUrl (round 7 HTTPS-only policy)', () {
    test('accepts well-formed https URLs', () {
      expect(isSecureUrl('https://odoo.example.com'), isTrue);
      expect(isSecureUrl('https://odoo.example.com:8443/odoo'), isTrue);
      expect(isSecureUrl('  https://odoo.example.com  '), isTrue,
          reason: 'the form trims before validating');
    });

    test('scheme is case-insensitive', () {
      expect(isSecureUrl('HTTPS://Odoo.Example.com'), isTrue);
    });

    test('rejects http and other schemes', () {
      expect(isSecureUrl('http://odoo.example.com'), isFalse);
      expect(isSecureUrl('ftp://odoo.example.com'), isFalse);
      expect(isSecureUrl('odoooclaw://session/abc'), isFalse);
    });

    test('rejects scheme-less and malformed input', () {
      expect(isSecureUrl('odoo.example.com'), isFalse);
      expect(isSecureUrl('not a url'), isFalse);
      expect(isSecureUrl(''), isFalse);
      expect(isSecureUrl('https://'), isFalse, reason: 'no host');
      expect(isSecureUrl('https:///path'), isFalse, reason: 'no host');
    });
  });

  group('OnboardingController login — HTTPS-only gate (round 7)', () {
    late _FakeOdooAuth auth;
    late TokenStore store;
    late OnboardingController controller;

    setUp(() {
      auth = _FakeOdooAuth();
      store = TokenStore(_MemorySecureStore());
      controller = OnboardingController(odooAuth: auth, tokenStore: store);
    });

    test('an http:// URL fails with InsecureUrlError and never touches '
        'the auth layer', () async {
      final result = await controller.login(
        odooUrl: 'http://odoo.example.com',
        login: 'admin',
        password: 'secret',
      );
      expect(result, isNull);
      expect(controller.state.error, isA<InsecureUrlError>());
      expect(auth.authCalls, 0,
          reason: 'the gate must run BEFORE authenticate()');
      expect(await store.load(), isNull, reason: 'nothing may be persisted');
    });

    test('a malformed URL fails with InsecureUrlError', () async {
      final result = await controller.login(
        odooUrl: 'odoo.example.com',
        login: 'admin',
        password: 'secret',
      );
      expect(result, isNull);
      expect(controller.state.error, isA<InsecureUrlError>());
      expect(auth.authCalls, 0);
    });

    test('an https:// URL still logs in end to end (no false rejection)',
        () async {
      final result = await controller.login(
        odooUrl: 'https://odoo.example.com',
        login: 'admin',
        password: 'secret',
      );
      expect(result, isNotNull);
      expect(result!.gatewayUrl, 'https://gateway.example.com');
      expect(auth.authCalls, 1);
      expect(auth.bootstrapCalls, 1);
      final session = await store.load();
      expect(session, isNotNull);
      expect(session!.odooUrl, 'https://odoo.example.com');
    });
  });
}