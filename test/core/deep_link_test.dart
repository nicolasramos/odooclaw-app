import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/core/deep_link.dart';

void main() {
  group('DeepLink parsing (D9)', () {
    test('odoooclaw://session/{id} routes to that session', () {
      final link = parseDeepLink('odoooclaw://session/abc123');
      expect(link, isA<SessionDeepLink>());
      expect((link as SessionDeepLink).sessionId, 'abc123');
    });

    test('unknown id still routes to the session screen (which then shows a notice)', () {
      final link = parseDeepLink('odoooclaw://session/unknown-id');
      expect(link, isA<SessionDeepLink>());
      expect((link as SessionDeepLink).sessionId, 'unknown-id');
    });

    test('unparseable link falls back to the session list', () {
      expect(parseDeepLink('https://example.com/foo'), isA<SessionListDeepLink>());
      expect(parseDeepLink(''), isA<SessionListDeepLink>());
      expect(parseDeepLink('garbage'), isA<SessionListDeepLink>());
    });

    test('session id with URL-encoded path separators is rejected (injection)', () {
      // NRA-6112 review: a decoded id containing '/' must never become a
      // SessionDeepLink — it would escape the /app/sessions/ prefix.
      expect(parseDeepLink('odoooclaw://session/abc%2F123'),
          isA<SessionListDeepLink>());
    });
  });

  group('DeepLink building', () {
    test('builds a session link from an id', () {
      final uri = buildSessionLink('s1');
      expect(uri.toString(), 'odoooclaw://session/s1');
    });
  });
}