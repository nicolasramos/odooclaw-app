
import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/core/gateway_client.dart';
import 'package:odooclaw_app/core/sse.dart';
import 'package:odooclaw_app/core/errors.dart';

import '../../tool/fake_gateway.dart';

/// The GatewayClient is the ONLY place the app talks HTTP to the gateway
/// (D4). These tests run it against the fake gateway over real sockets.
void main() {
  late FakeGatewayServer server;
  late String baseUrl;
  late GatewayClient client;

  setUp(() async {
    server = FakeGatewayServer();
    final http = await server.start(0);
    baseUrl = 'http://127.0.0.1:${http.port}';
    server.seedSession(FakeSession('s1', 'Presupuesto Pepita'));
    client = GatewayClient(baseUrl: baseUrl, token: 'fake-token');
  });

  test('fetches and maps the session list', () async {
    final sessions = await client.fetchSessions();
    expect(sessions, hasLength(1));
    expect(sessions.first.id, 's1');
    expect(sessions.first.subject, 'Presupuesto Pepita');
  });

  test('fetches a session by id', () async {
    final session = await client.fetchSession('s1');
    expect(session.id, 's1');
  });

  test('unknown session raises NotFoundError', () async {
    await expectLater(
      client.fetchSession('nope'),
      throwsA(isA<NotFoundError>()),
    );
  });

  test('sends a message and streams events (CA3)', () async {
    final events = <SseEvent>[];
    await client.sendMessage(
      sessionId: 's1',
      text: 'hola',
      onEvent: events.add,
    );
    expect(events.where((e) => e.type == 'delta'), isNotEmpty);
    expect(events.last.type, 'done');
  });

  test('fetches artifacts mapped', () async {
    final artifacts = await client.fetchArtifacts('s1');
    expect(artifacts, isEmpty); // no artifacts seeded in this session
  });

  test('fetches jobs mapped', () async {
    final jobs = await client.fetchJobs('s1');
    expect(jobs, isEmpty);
  });

  test('creates a job and lists it back (CA9)', () async {
    final job = await client.createJob(
      sessionId: 's1',
      name: 'Recordatorio',
      scheduleJson: {'expr': '0 9 * * *', 'tz': 'Europe/Madrid'},
      message: 'hola',
    );
    expect(job.id, isNotEmpty);
    final jobs = await client.fetchJobs('s1');
    expect(jobs, hasLength(1));
    expect(jobs.first.name, 'Recordatorio');
  });

  test('pauses a job (CA10)', () async {
    final created = await client.createJob(
      sessionId: 's1',
      name: 'X',
      scheduleJson: {'expr': '* * * * *'},
      message: 'm',
    );
    final paused = await client.pauseJob('s1', created.id);
    expect(paused.enabled, isFalse);
    expect(paused.nextRunAtMs, isNull);
  });
}

/// Marker type used by the test to recognise the app's NotFoundError
/// without importing the app's sealed hierarchy in the expectation.
class NotFoundErrorLike implements Exception {
  const NotFoundErrorLike();
}
