import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/data/odoo_auth.dart';
import 'package:odooclaw_app/core/errors.dart';

void main() {
  group('OdooAuth — authenticate (D2 step 1)', () {
    late _FakeOdooServer odoo;
    late OdooAuth auth;

    setUp(() async {
      odoo = _FakeOdooServer();
      final http = await odoo.start(0);
      auth = OdooAuth(odooUrl: 'http://127.0.0.1:${http.port}');
    });

    test('returns session cookie and uid on success', () async {
      final result = await auth.authenticate(login: 'admin', password: 'secret');
      expect(result.uid, 2);
      expect(result.sessionId, 'sess-abc');
      expect(result.db, 'odoo18');
      expect(result.cookie, 'session_id=sess-abc');
    });

    test('sends db when provided (multi-db hosts)', () async {
      final result = await auth.authenticate(
          login: 'admin', password: 'secret', db: 'specific');
      expect(result.db, 'specific');
    });

    test('wrong password raises CredentialsError', () async {
      await expectLater(
        auth.authenticate(login: 'admin', password: 'wrong'),
        throwsA(isA<CredentialsError>()),
      );
    });

    test('missing database raises DatabaseMissingError', () async {
      await expectLater(
        auth.authenticate(login: 'admin', password: 'secret', db: 'nope'),
        throwsA(isA<DatabaseMissingError>()),
      );
    });

    test('server down raises NetworkError', () async {
      final dead = OdooAuth(odooUrl: 'http://127.0.0.1:1');
      await expectLater(
        dead.authenticate(login: 'a', password: 'b'),
        throwsA(isA<NetworkError>()),
      );
    });
  });
}

/// Minimal Odoo JSON-RPC fake for `/web/session/authenticate`.
class _FakeOdooServer {
  Future<HttpServer> start(int port) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    server.listen((request) async {
      final body = await utf8.decoder.bind(request).join();
      final json = jsonDecode(body) as Map<String, dynamic>;
      final params = json['params'] as Map<String, dynamic>? ?? {};
      final login = params['login'];
      final password = params['password'];
      final db = params['db'];

      if (login == 'admin' && password == 'secret') {
        if (db == 'nope') {
          request.response
            ..statusCode = 200
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'jsonrpc': '2.0',
              'error': {
                'name': 'odoo.exceptions.AccessDenied',
                'message': 'Database undefined',
                'code': 100,
              },
            }));
        } else {
          request.response
            ..statusCode = 200
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'jsonrpc': '2.0',
              'result': {
                'uid': 2,
                'session_id': 'sess-abc',
                'user_context': {'tz': 'Europe/Madrid'},
                'user_login': 'admin',
                'db': db ?? 'odoo18',
                'company_id': 1,
                'server_serie': '18.0',
                'username': 'admin',
              },
            }));
        }
      } else {
        request.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'jsonrpc': '2.0',
            'error': {
              'name': 'odoo.exceptions.AccessDenied',
              'message': 'Access Denied',
              'code': 100,
            },
          }));
      }
      await request.response.close();
    });
    return server;
  }
}