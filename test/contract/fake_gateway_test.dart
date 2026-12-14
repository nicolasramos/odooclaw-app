import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/core/sse.dart';
import 'package:odooclaw_app/data/models.dart';

import '../../tool/fake_gateway.dart';

/// Contract tests against the fake gateway (spec §8: "Contrato (sin
/// NRA-6107)"). When the real gateway lands, these same assertions run
/// against it and the fake is the referee.
void main() {
  late FakeGatewayServer server;
  late String baseUrl;

  setUp(() async {
    server = FakeGatewayServer();
    final http = await server.start(0);
    baseUrl = 'http://127.0.0.1:${http.port}';
    server.seedSession(FakeSession('s1', 'Presupuesto Pepita')
      ..artifacts.add(FakeArtifact(id: 1, name: 'Presupuesto S00042', html: '<p>Hola</p>'))
      ..jobs.add(FakeJob(id: 'job1', name: 'Recordatorio', schedule: {'expr': '0 9 * * *'}, payload: {'kind': 'message'}, enabled: true)));
  });

  test('health returns ok', () async {
    final res = await _get('$baseUrl/health');
    expect(res.$1, 200);
    expect(res.$2['status'], 'ok');
  });

  test('sessions list contains the seeded session', () async {
    final res = await _get('$baseUrl/app/sessions');
    expect(res.$1, 200);
    final sessions = (res.$2['sessions'] as List).cast<Map<String, dynamic>>();
    expect(sessions, hasLength(1));
    expect(Session.fromMap(sessions.first).subject, 'Presupuesto Pepita');
  });

  test('session detail returns the session', () async {
    final res = await _get('$baseUrl/app/sessions/s1');
    expect(res.$1, 200);
    expect(Session.fromMap(res.$2).id, 's1');
  });

  test('unknown session is 404', () async {
    final res = await _get('$baseUrl/app/sessions/nope');
    expect(res.$1, 404);
  });

  test('streaming message emits deltas before done (CA3)', () async {
    final res = await _postSse('$baseUrl/app/sessions/s1/message', {'text': 'hola'});
    expect(res.statusCode, 200);
    final events = await parseSseStream(res).toList();
    expect(events.where((e) => e.type == 'delta'), isNotEmpty);
    expect(events.last.type, 'done');
    expect(events.last.data['session_id'], 's1');
    // CA3: the first delta arrives before done.
    final firstDelta = events.indexWhere((e) => e.type == 'delta');
    final done = events.indexWhere((e) => e.type == 'done');
    expect(firstDelta, lessThan(done));
  });

  test('after streaming, the session carries the last message', () async {
    final res = await _postSse('$baseUrl/app/sessions/s1/message', {'text': 'hola'});
    // Consume the stream: the gateway updates last_message while streaming.
    await res.drain<void>();
    final detail = await _get('$baseUrl/app/sessions/s1');
    expect(detail.$2['last_message'], isNotEmpty);
  });

  test('artifacts list returns the seeded artifact with content', () async {
    final res = await _get('$baseUrl/app/sessions/s1/artifacts');
    expect(res.$1, 200);
    final artifacts = (res.$2['artifacts'] as List).cast<Map<String, dynamic>>();
    expect(artifacts, hasLength(1));
    final a = Artifact.fromMap(artifacts.first);
    expect(a.name, 'Presupuesto S00042');
    expect(a.contentHtml, '<p>Hola</p>');
    expect(a.hasRecord, isTrue);
  });

  test('jobs list returns the seeded job', () async {
    final res = await _get('$baseUrl/app/sessions/s1/jobs');
    expect(res.$1, 200);
    final jobs = (res.$2['jobs'] as List).cast<Map<String, dynamic>>();
    expect(jobs, hasLength(1));
    expect(Job.fromMap(jobs.first).id, 'job1');
  });

  test('creating a job adds it to the session (CA9)', () async {
    final res = await _postJson('$baseUrl/app/sessions/s1/jobs', {
      'name': 'Nuevo',
      'schedule': {'expr': '0 9 * * *', 'tz': 'Europe/Madrid'},
      'payload': {'kind': 'message', 'message': 'x', 'channel': 'app', 'to': '7', 'sessionId': 's1'},
    });
    expect(res.$1, 201);
    final list = await _get('$baseUrl/app/sessions/s1/jobs');
    final jobs = (list.$2['jobs'] as List).cast<Map<String, dynamic>>();
    expect(jobs, hasLength(2));
  });

  test('pausing a job disables it (CA10)', () async {
    final res = await _patchJson('$baseUrl/app/sessions/s1/jobs/job1', {'enabled': false});
    expect(res.$1, 200);
    expect(res.$2['enabled'], isFalse);
    expect(res.$2['next_run_at_ms'], isNull);
  });

  test('bootstrap returns gateway url, token and user (D2)', () async {
    final res = await _postJson('$baseUrl/app/bootstrap', {});
    expect(res.$1, 200);
    final b = BootstrapResult.fromMap(res.$2);
    expect(b.gatewayUrl, isNotEmpty);
    expect(b.token, 'fake-token');
    expect(b.userId, '7');
  });
}

Future<(int, Map<String, dynamic>)> _get(String url) async {
  final client = HttpClient();
  final req = await client.getUrl(Uri.parse(url));
  final res = await req.close();
  final body = await utf8.decoder.bind(res).join();
  client.close();
  return (res.statusCode, body.isEmpty ? <String, dynamic>{} : jsonDecode(body) as Map<String, dynamic>);
}

Future<(int, Map<String, dynamic>)> _postJson(String url, Object body) async {
  final client = HttpClient();
  final req = await client.postUrl(Uri.parse(url));
  req.headers.contentType = ContentType.json;
  req.write(jsonEncode(body));
  final res = await req.close();
  final text = await utf8.decoder.bind(res).join();
  client.close();
  return (res.statusCode, text.isEmpty ? <String, dynamic>{} : jsonDecode(text) as Map<String, dynamic>);
}

Future<(int, Map<String, dynamic>)> _patchJson(String url, Object body) async {
  final client = HttpClient();
  final req = await client.openUrl('PATCH', Uri.parse(url));
  req.headers.contentType = ContentType.json;
  req.write(jsonEncode(body));
  final res = await req.close();
  final text = await utf8.decoder.bind(res).join();
  client.close();
  return (res.statusCode, text.isEmpty ? <String, dynamic>{} : jsonDecode(text) as Map<String, dynamic>);
}

Future<HttpClientResponse> _postSse(String url, Object body) async {
  final client = HttpClient();
  final req = await client.postUrl(Uri.parse(url));
  req.headers.contentType = ContentType.json;
  req.write(jsonEncode(body));
  return req.close();
}