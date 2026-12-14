import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// A local stand-in for the NRA-6107 gateway.
///
/// Implements the contract in docs/CONTRACT.md exactly, so the app can be
/// built and tested before the real gateway exists (spec §11, step 2).
/// It is also the referee when the real implementation diverges: the
/// contract tests run against both.
///
/// Usage: `dart tool/fake_gateway.dart [--port 8790]`
Future<void> main(List<String> args) async {
  var port = 8790;
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--port' && i + 1 < args.length) {
      port = int.parse(args[i + 1]);
    }
  }
  final server = await FakeGatewayServer().start(port);
  stdout.writeln('fake_gateway listening on :$port');
  await server.close();
}

/// In-memory fake gateway implementing the /app/ contract.
class FakeGatewayServer {
  final _sessions = <String, FakeSession>{};

  Future<HttpServer> start(int port) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    server.listen(handle);
    return server;
  }

  /// Handles one request; returns the status code written.
  Future<int> handle(HttpRequest request) async {
    final path = request.uri.path;
    final method = request.method;

    // --- health ---
    if (path == '/health') {
      return _respond(request, 200, {'status': 'ok'});
    }

    // --- bootstrap (served by the Odoo module in production; the fake
    // plays the gateway side so the app can be tested end to end) ---
    if (method == 'POST' && path == '/app/bootstrap') {
      return _respond(request, 200, {
        'gateway_url': 'http://127.0.0.1:8790',
        'token': 'fake-token',
        'expires_at': DateTime.now()
            .add(const Duration(minutes: 15))
            .toUtc()
            .toIso8601String(),
        'user_id': '7',
        'db': 'fakedb',
      });
    }

    // --- sessions list ---
    if (method == 'GET' && path == '/app/sessions') {
      final list = _sessions.values.map((s) => s.toJson()).toList()
        ..sort((a, b) => (b['updated_at'] as String)
            .compareTo(a['updated_at'] as String));
      return _respond(request, 200, {'sessions': list});
    }

    // --- session detail ---
    final sessionMatch =
        RegExp(r'^/app/sessions/([^/]+)$').firstMatch(path);
    if (method == 'GET' && sessionMatch != null) {
      final session = _sessions[sessionMatch.group(1)!];
      if (session == null) {
        return _respond(request, 404, {'error': 'not_found'});
      }
      return _respond(request, 200, session.toJson());
    }

    // --- streaming message ---
    final messageMatch =
        RegExp(r'^/app/sessions/([^/]+)/message$').firstMatch(path);
    if (method == 'POST' && messageMatch != null) {
      final session = _sessions[messageMatch.group(1)!];
      if (session == null) {
        return _respond(request, 404, {'error': 'not_found'});
      }
      return _streamMessage(request, session);
    }

    // --- artifacts ---
    final artifactMatch =
        RegExp(r'^/app/sessions/([^/]+)/artifacts$').firstMatch(path);
    if (method == 'GET' && artifactMatch != null) {
      final session = _sessions[artifactMatch.group(1)!];
      if (session == null) {
        return _respond(request, 404, {'error': 'not_found'});
      }
      return _respond(request, 200, {
        'artifacts': session.artifacts
            .map((a) => {
                  'id': a.id,
                  'name': a.name,
                  'artifact_type': 'document',
                  'artifact_role': 'quote',
                  'created': DateTime.now().toUtc().toIso8601String(),
                  'record': {'model': 'sale.order', 'res_id': 42},
                  'content_html': a.html,
                  'content_truncated': false,
                })
            .toList(),
      });
    }

    // --- jobs ---
    final jobsMatch = RegExp(r'^/app/sessions/([^/]+)/jobs$').firstMatch(path);
    if (method == 'GET' && jobsMatch != null) {
      final session = _sessions[jobsMatch.group(1)!];
      if (session == null) {
        return _respond(request, 404, {'error': 'not_found'});
      }
      return _respond(request, 200, {
        'jobs': session.jobs.map((j) => j.toJson()).toList(),
      });
    }
    if (method == 'POST' && jobsMatch != null) {
      final session = _sessions[jobsMatch.group(1)!];
      if (session == null) {
        return _respond(request, 404, {'error': 'not_found'});
      }
      final body = await _readJson(request);
      final job = FakeJob(
        id: 'job-${session.jobs.length + 1}',
        name: body['name'] as String? ?? '',
        schedule: body['schedule'] as Map<String, dynamic>? ?? {},
        payload: body['payload'] as Map<String, dynamic>? ?? {},
        enabled: true,
      );
      session.jobs.add(job);
      return _respond(request, 201, job.toJson());
    }

    // --- pause a job ---
    final pauseMatch = RegExp(r'^/app/sessions/([^/]+)/jobs/([^/]+)$')
        .firstMatch(path);
    if (method == 'PATCH' && pauseMatch != null) {
      final session = _sessions[pauseMatch.group(1)!];
      final job = session?.jobs
          .where((j) => j.id == pauseMatch.group(2))
          .firstOrNull;
      if (job == null) {
        return _respond(request, 404, {'error': 'not_found'});
      }
      final body = await _readJson(request);
      job.enabled = body['enabled'] as bool? ?? false;
      if (!job.enabled) job.nextRunAtMs = null;
      return _respond(request, 200, job.toJson());
    }

    return _respond(request, 404, {'error': 'not_found'});
  }

  Future<int> _streamMessage(HttpRequest request, FakeSession session) async {
    request.response
      ..statusCode = 200
      ..headers.contentType = ContentType('text', 'event-stream')
      ..headers.set('Cache-Control', 'no-cache')
      ..headers.set('Connection', 'keep-alive');

    // Deltas first, then done — CA3 requires deltas BEFORE done.
    final words = ['Hola', ' ', 'soy', ' ', 'el', ' ', 'agente'];
    for (final word in words) {
      request.response.write('data: ${jsonEncode({'type': 'delta', 'text': word})}\n\n');
      await request.response.flush();
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    session.lastMessage = words.join();
    session.updatedAt = DateTime.now().toUtc();
    request.response
        .write('data: ${jsonEncode({'type': 'done', 'session_id': session.id, 'message_id': session.messageId})}\n\n');
    await request.response.flush();
    await request.response.close();
    session.messageId++;
    return 200;
  }

  Future<int> _respond(HttpRequest request, int status, Object body) async {
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body));
    await request.response.close();
    return status;
  }

  Future<Map<String, dynamic>> _readJson(HttpRequest request) async {
    final body = await utf8.decoder.bind(request).join();
    if (body.isEmpty) return {};
    return jsonDecode(body) as Map<String, dynamic>;
  }

  /// Seeds a session for tests.
  void seedSession(FakeSession session) => _sessions[session.id] = session;
}

class FakeSession {
  FakeSession(this.id, [this.subject = '']) {
    updatedAt = DateTime.now().toUtc();
  }

  final String id;
  String subject;
  String lastMessage = '';
  DateTime? updatedAt;
  int messageId = 100;
  final List<FakeJob> jobs = [];
  final List<FakeArtifact> artifacts = [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': '7',
        'workspace': '/fake/ws',
        'channel': 'app',
        'document': '',
        'subject': subject,
        'state': 'open',
        'last_message': lastMessage,
        'updated_at': (updatedAt ?? DateTime.now().toUtc()).toIso8601String(),
      };
}

class FakeArtifact {
  FakeArtifact({required this.id, required this.name, required this.html});

  final int id;
  final String name;
  final String html;
}

class FakeJob {
  FakeJob({
    required this.id,
    required this.name,
    required this.schedule,
    required this.payload,
    required this.enabled,
  });

  final String id;
  final String name;
  final Map<String, dynamic> schedule;
  final Map<String, dynamic> payload;
  bool enabled;
  int? nextRunAtMs = 1796774202534;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'enabled': enabled,
        'schedule': schedule,
        'payload': payload,
        'next_run_at_ms': nextRunAtMs,
        'state': enabled ? 'idle' : 'paused',
      };
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}