import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/data/models.dart';

void main() {
  group('Session model', () {
    test('maps a full session payload', () {
      final s = Session.fromMap({
        'id': 'abc123',
        'user_id': '7',
        'workspace': '/data/ws',
        'channel': 'app',
        'document': 'S00042',
        'subject': 'Presupuesto Pepita',
        'state': 'open',
        'last_message': '¿Algo más?',
        'updated_at': '2026-12-08T10:00:00Z',
      });
      expect(s.id, 'abc123');
      expect(s.userId, '7');
      expect(s.document, 'S00042');
      expect(s.subject, 'Presupuesto Pepita');
      expect(s.state, 'open');
      expect(s.lastMessage, '¿Algo más?');
      expect(s.updatedAt, isNotNull);
    });

    test('tolerates missing optional fields', () {
      final s = Session.fromMap({'id': 'x1'});
      expect(s.id, 'x1');
      expect(s.subject, '');
      expect(s.document, '');
      expect(s.state, '');
      expect(s.lastMessage, '');
      expect(s.updatedAt, isNull);
    });

    test('tolerates unknown extra fields', () {
      final s = Session.fromMap({
        'id': 'x2',
        'subject': 'S',
        'future_field': {'a': 1},
        'another': true,
      });
      expect(s.id, 'x2');
      expect(s.subject, 'S');
    });

    test('tolerates null values', () {
      final s = Session.fromMap({'id': 'x3', 'subject': null, 'state': null});
      expect(s.id, 'x3');
      expect(s.subject, '');
      expect(s.state, '');
    });

    test('tolerates wrong-typed fields without crashing', () {
      final s = Session.fromMap({'id': 'x4', 'subject': 42, 'updated_at': 'not-a-date'});
      expect(s.subject, '');
      expect(s.updatedAt, isNull);
    });
  });

  group('Artifact model', () {
    test('maps a full artifact payload', () {
      final a = Artifact.fromMap({
        'id': 123,
        'name': 'Presupuesto S00042',
        'artifact_type': 'document',
        'artifact_role': 'quote',
        'created': '2026-12-08T09:00:00Z',
        'record': {'model': 'sale.order', 'res_id': 42},
        'content_html': '<p>Hola</p>',
        'content_truncated': false,
      });
      expect(a.id, 123);
      expect(a.name, 'Presupuesto S00042');
      expect(a.artifactType, 'document');
      expect(a.artifactRole, 'quote');
      expect(a.recordModel, 'sale.order');
      expect(a.recordResId, 42);
      expect(a.contentHtml, '<p>Hola</p>');
      expect(a.isTruncated, isFalse);
    });

    test('marks truncated artifacts', () {
      final a = Artifact.fromMap({
        'id': 1,
        'name': 'Big',
        'content_html': 'x' * 100,
        'content_truncated': true,
      });
      expect(a.isTruncated, isTrue);
    });

    test('record fields are optional', () {
      final a = Artifact.fromMap({'id': 2, 'name': 'NoRecord'});
      expect(a.recordModel, isNull);
      expect(a.recordResId, isNull);
      expect(a.hasRecord, isFalse);
    });

    test('record may be null explicitly', () {
      final a = Artifact.fromMap({'id': 3, 'record': null});
      expect(a.hasRecord, isFalse);
    });

    test('unknown fields do not break', () {
      final a = Artifact.fromMap({
        'id': 4,
        'name': 'N',
        'brand_new': 'x',
      });
      expect(a.id, 4);
      expect(a.name, 'N');
    });
  });

  group('Job model', () {
    test('maps a full job payload', () {
      final j = Job.fromMap({
        'id': 'job1',
        'name': 'Recordatorio',
        'enabled': true,
        'schedule': {'expr': '0 9 * * *', 'tz': 'Europe/Madrid'},
        'payload': {
          'kind': 'message',
          'message': 'Hola',
          'channel': 'app',
          'to': '7',
          'sessionId': 'abc123',
        },
        'next_run_at_ms': 1796774202534,
        'state': 'idle',
      });
      expect(j.id, 'job1');
      expect(j.name, 'Recordatorio');
      expect(j.enabled, isTrue);
      expect(j.scheduleExpr, '0 9 * * *');
      expect(j.scheduleTz, 'Europe/Madrid');
      expect(j.sessionId, 'abc123');
      expect(j.nextRunAtMs, 1796774202534);
    });

    test('schedule kinds: at / every / expr', () {
      final at = Job.fromMap({'id': 'a', 'schedule': {'atMs': 123}});
      expect(at.scheduleKind, 'at');
      final every = Job.fromMap({'id': 'b', 'schedule': {'everyMs': 456}});
      expect(every.scheduleKind, 'every');
      final expr = Job.fromMap({'id': 'c', 'schedule': {'expr': '* * * * *', 'tz': 'UTC'}});
      expect(expr.scheduleKind, 'expr');
    });

    test('missing schedule degrades gracefully', () {
      final j = Job.fromMap({'id': 'd', 'name': 'x'});
      expect(j.scheduleKind, '');
      expect(j.scheduleExpr, isNull);
    });

    test('payload.sessionId is optional (D8)', () {
      final j = Job.fromMap({'id': 'e', 'payload': {'kind': 'message'}});
      expect(j.sessionId, isNull);
    });

    test('unknown fields do not break', () {
      final j = Job.fromMap({'id': 'f', 'unknown': 1});
      expect(j.id, 'f');
    });
  });

  group('BootstrapResult', () {
    test('maps the bootstrap response', () {
      final b = BootstrapResult.fromMap({
        'gateway_url': 'https://gw.example.com',
        'token': 'tok',
        'expires_at': '2026-12-08T12:00:00Z',
        'user_id': '7',
        'db': 'odoo18',
      });
      expect(b.gatewayUrl, 'https://gw.example.com');
      expect(b.token, 'tok');
      expect(b.expiresAt, isNotNull);
      expect(b.userId, '7');
      expect(b.db, 'odoo18');
    });

    test('missing optional db is tolerated', () {
      final b = BootstrapResult.fromMap({
        'gateway_url': 'g',
        'token': 't',
        'expires_at': '2026-12-08T12:00:00Z',
        'user_id': '7',
      });
      expect(b.db, isNull);
    });
  });
}