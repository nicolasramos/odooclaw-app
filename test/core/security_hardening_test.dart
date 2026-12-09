import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/core/deep_link.dart';
import 'package:odooclaw_app/core/gateway_client.dart';
import 'package:odooclaw_app/core/errors.dart';
import 'package:odooclaw_app/core/navigation_allowlist.dart';

void main() {
  group('Deep-link id safety (NRA-6112 review)', () {
    test('malformed percent-encoding never throws (falls back to list)', () {
      expect(parseDeepLink('odoooclaw://session/%zz'),
          isA<SessionListDeepLink>());
      expect(parseDeepLink('odoooclaw://session/%E0%A4%A'),
          isA<SessionListDeepLink>());
    });

    test('decoded id containing path separators is rejected (no injection)',
        () {
      expect(parseDeepLink('odoooclaw://session/abc%2F123'),
          isA<SessionListDeepLink>());
      expect(parseDeepLink('odoooclaw://session/a%2Fb%3Fx%3Dy'),
          isA<SessionListDeepLink>());
    });

    test('query/fragment trickery in the link is rejected', () {
      expect(parseDeepLink('odoooclaw://session/abc?x=1'),
          isA<SessionListDeepLink>());
      expect(parseDeepLink('odoooclaw://session/abc#frag'),
          isA<SessionListDeepLink>());
    });

    test('valid ids still parse', () {
      final link = parseDeepLink('odoooclaw://session/abc123');
      expect(link, isA<SessionDeepLink>());
      expect((link as SessionDeepLink).sessionId, 'abc123');
    });
  });

  group('Odoo embed navigation allowlist (NRA-6112 review)', () {
    test('allows same host with any path and port', () {
      expect(
        isAllowedOdooNavigation(
          'https://odoo.client.es:8069/shop',
          'https://odoo.client.es',
        ),
        isTrue,
      );
    });

    test('rejects lookalike hosts and subdomain spoofing', () {
      expect(
        isAllowedOdooNavigation(
          'https://odoo.client.es.evil.com/x',
          'https://odoo.client.es',
        ),
        isFalse,
      );
      expect(
        isAllowedOdooNavigation(
          'https://evil.com/odoo.client.es',
          'https://odoo.client.es',
        ),
        isFalse,
      );
      expect(
        isAllowedOdooNavigation(
          'https://odooclient.es',
          'https://odoo.client.es',
        ),
        isFalse,
      );
    });

    test('rejects other schemes', () {
      expect(
        isAllowedOdooNavigation('javascript:alert(1)', 'https://odoo.x.es'),
        isFalse,
      );
      expect(
        isAllowedOdooNavigation('file:///etc/passwd', 'https://odoo.x.es'),
        isFalse,
      );
      expect(
        isAllowedOdooNavigation('http://odoo.x.es', 'https://odoo.x.es'),
        isFalse,
      );
    });
  });

  group('Gateway client id safety (NRA-6112 review)', () {
    late HttpServer server;
    late GatewayClient client;
    final receivedPaths = <String>[];

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      receivedPaths.clear();
      server.listen((request) {
        receivedPaths.add(request.uri.path);
        request.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write('{"sessions":[]}');
        request.response.close();
      });
      client = GatewayClient(
        baseUrl: 'http://localhost:${server.port}',
        token: 't',
      );
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('session id with a slash is percent-encoded in the request path',
        () async {
      await client.fetchSession('../admin/x');
      expect(receivedPaths.single, '/app/sessions/..%2Fadmin%2Fx');
    });

    test('session id cannot escape the path prefix', () async {
      await client.fetchSession('../../secrets');
      expect(receivedPaths.single, '/app/sessions/..%2F..%2Fsecrets');
    });

    test('empty session id is rejected before any request', () async {
      expect(
        () => client.fetchSession(''),
        throwsA(isA<GatewayError>()),
      );
      expect(receivedPaths, isEmpty);
    });
  });
}
