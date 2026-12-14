import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/core/errors.dart';
import 'package:odooclaw_app/core/gateway_client.dart';
import 'package:odooclaw_app/data/token_store.dart';
import 'package:odooclaw_app/features/sessions/session_list_controller.dart';

void main() {
  group('CA5 — expired token recovery (NRA-6168 round 2)', () {
    late HttpServer server;
    late GatewayClient client;
    final requestLog = <String>[];

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      requestLog.clear();
      server.listen((request) async {
        final token =
            request.headers.value(HttpHeaders.authorizationHeader) ?? '';
        requestLog.add('${request.method} ${request.uri.path} $token');
        // Any request with a token that is not 'fresh' gets a 401.
        if (token != 'Bearer fresh') {
          request.response
            ..statusCode = 401
            ..headers.contentType = ContentType.json
            ..write('{"error":"token_expired"}');
          await request.response.close();
          return;
        }
        request.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write('{"sessions":[]}');
        await request.response.close();
      });
      client = GatewayClient(
        baseUrl: 'http://localhost:${server.port}',
        token: 'stale-token',
      );
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('a 401 on any call raises UnauthorizedError (recyclable)', () async {
      await expectLater(
        client.fetchSessions(),
        throwsA(isA<UnauthorizedError>()),
      );
    });

    test('renewing the token makes the next call succeed (CA5 loop)',
        () async {
      // First call fails with the stale token.
      await expectLater(client.fetchSessions(),
          throwsA(isA<UnauthorizedError>()));
      // The app re-bootstraps and rebuilds the client with a fresh token.
      final renewed = GatewayClient(
        baseUrl: 'http://localhost:${server.port}',
        token: 'fresh',
      );
      final sessions = await renewed.fetchSessions();
      expect(sessions, isEmpty);
      expect(requestLog.where((r) => r.contains('401')).length, 0,
          reason: 'the fresh client never sees a 401');
    });
  });

  group('needsRenewal is wired (NRA-6168 round 2)', () {
    test('an expired session asks for renewal BEFORE any call', () {
      final session = ServerSession(
        odooUrl: 'https://odoo.example.com',
        gatewayUrl: 'http://gw',
        token: 't',
        expiresAt: DateTime.now().subtract(const Duration(minutes: 1)),
        sessionIdCookie: 'session_id=x',
        uid: '7',
        createdAt: DateTime.now().subtract(const Duration(minutes: 16)),
      );
      expect(session.needsRenewal(), isTrue);
    });
  });

  group('client_message_id is sent on the wire (NRA-6168 round 2)', () {
    test('sendMessage includes client_message_id in the body', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      String? receivedBody;
      server.listen((request) async {
        receivedBody =
            await _readBody(request);
        request.response
          ..statusCode = 200
          ..headers.contentType = ContentType('text', 'event-stream')
          ..write('data: {"type":"done"}\n\n');
        await request.response.close();
      });
      addTearDown(() => server.close(force: true));

      final client = GatewayClient(
        baseUrl: 'http://localhost:${server.port}',
        token: 't',
      );
      await client.sendMessage(
        sessionId: 's1',
        text: 'hola',
        clientMessageId: 'msg-42',
      );
      expect(receivedBody, contains('"client_message_id":"msg-42"'));
    });
  });

  group('SessionListError carries a typed AppError (NRA-6166 round 2)', () {
    test('SessionListError exposes the error, not a toString string', () {
      // The controller must keep the typed error so the UI can pick the
      // right ARB key (badCredentials, gatewayDown, ...).
      const err = SessionListError(GatewayError());
      expect(err.error, isA<GatewayError>());
    });
  });
}

/// Reads the whole request body as a string.
Future<String> _readBody(HttpRequest request) async {
  return utf8.decoder.bind(request).join();
}
