import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'errors.dart';
import 'sse.dart';
import '../data/models.dart';

/// Percent-encodes a path segment so an id can never escape its path
/// prefix (NRA-6112 review). Empty ids are rejected before any request.
String _seg(String value) {
  if (value.isEmpty) {
    throw const GatewayError('Identificador vacío en la petición');
  }
  return Uri.encodeComponent(value);
}

/// The single HTTP point of contact with the gateway (D4, spec §11).
///
/// Every screen talks to the gateway through this client, never through
/// raw HTTP: when NRA-6107 fixes a different contract, only this file
/// and the SSE parser change.
class GatewayClient {
  GatewayClient({required this.baseUrl, required this.token});

  final String baseUrl;
  final String token;

  static const _timeout = Duration(seconds: 30);

  Future<List<Session>> fetchSessions() async {
    final body = await _get('/app/sessions');
    final list = (body['sessions'] as List? ?? [])
        .cast<Map<String, dynamic>>()
        .map(Session.fromMap)
        .toList();
    return list;
  }

  Future<Session> fetchSession(String id) async {
    final body = await _get('/app/sessions/${_seg(id)}');
    return Session.fromMap(body);
  }

  /// POSTs a message and streams the SSE response (CA3, D4).
  ///
  /// [onEvent] is called for every event as it arrives; [onError] is
  /// called once with the terminal error when the stream fails or ends
  /// without `done` (D12). The returned Future completes when the stream
  /// closes.
  Future<void> sendMessage({
    required String sessionId,
    String? text,
    List<int>? audio,
    String? clientMessageId,
    void Function(SseEvent event)? onEvent,
    void Function(AppError error)? onError,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = _timeout;
    try {
      final uri = Uri.parse('$baseUrl/app/sessions/${_seg(sessionId)}/message');
      final request = await client.postUrl(uri);
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode({
        if (text != null) 'text': text,
        if (audio != null) 'audio_base64': base64Encode(audio),
        if (clientMessageId != null) 'client_message_id': clientMessageId,
      }));
      final response = await request.close().timeout(_timeout);
      if (response.statusCode != 200) {
        final err = classifyHttpError(response.statusCode, '');
        await response.drain<void>();
        throw err;
      }
      var sawDone = false;
      await for (final event in parseSseStream(response)) {
        if (event.type == 'error') {
          onError?.call(GatewayError(
              event.data['message'] as String? ?? 'Gateway error'));
          continue;
        }
        if (event.type == 'done') sawDone = true;
        onEvent?.call(event);
      }
      if (!sawDone) {
        // Stream closed without done: incomplete turn, never "sent" (D12).
        onError?.call(const GatewayError('Respuesta incompleta'));
      }
    } on SocketException catch (e) {
      final err = classifySocketError(e.message);
      onError?.call(err);
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  /// Registers the FCM device token (declared contract, D9).
  Future<void> registerDevice({required String token}) async {
    await _postJson('/app/devices', {'token': token});
  }

  Future<List<Artifact>> fetchArtifacts(String sessionId) async {
    final body = await _get('/app/sessions/${_seg(sessionId)}/artifacts');
    final list = (body['artifacts'] as List? ?? [])
        .cast<Map<String, dynamic>>()
        .map(Artifact.fromMap)
        .toList();
    return list;
  }

  Future<List<Job>> fetchJobs(String sessionId) async {
    final body = await _get('/app/sessions/${_seg(sessionId)}/jobs');
    final list = (body['jobs'] as List? ?? [])
        .cast<Map<String, dynamic>>()
        .map(Job.fromMap)
        .toList();
    return list;
  }

  Future<Job> createJob({
    required String sessionId,
    required String name,
    required Map<String, dynamic> scheduleJson,
    required String message,
  }) async {
    final body = await _postJson('/app/sessions/${_seg(sessionId)}/jobs', {
      'name': name,
      'schedule': scheduleJson,
      'payload': {
        'kind': 'message',
        'message': message,
        'channel': 'app',
        'sessionId': sessionId,
      },
    });
    return Job.fromMap(body);
  }

  Future<Job> pauseJob(String sessionId, String jobId) async {
    final body = await _patchJson('/app/sessions/${_seg(sessionId)}/jobs/${_seg(jobId)}', {
      'enabled': false,
    });
    return Job.fromMap(body);
  }

  Future<Job> resumeJob(String sessionId, String jobId) async {
    final body = await _patchJson('/app/sessions/${_seg(sessionId)}/jobs/${_seg(jobId)}', {
      'enabled': true,
    });
    return Job.fromMap(body);
  }

  Future<Map<String, dynamic>> _get(String path) async {
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final request = await client.getUrl(Uri.parse('$baseUrl$path'));
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      final response = await request.close().timeout(_timeout);
      final text = await utf8.decoder.bind(response).join();
      return _decodeOrThrow(response.statusCode, text);
    } on SocketException catch (e) {
      throw classifySocketError(e.message);
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, dynamic>> _postJson(String path, Object body) async {
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final request = await client.postUrl(Uri.parse('$baseUrl$path'));
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
      final response = await request.close().timeout(_timeout);
      final text = await utf8.decoder.bind(response).join();
      return _decodeOrThrow(response.statusCode, text);
    } on SocketException catch (e) {
      throw classifySocketError(e.message);
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, dynamic>> _patchJson(String path, Object body) async {
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final request = await client.openUrl('PATCH', Uri.parse('$baseUrl$path'));
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
      final response = await request.close().timeout(_timeout);
      final text = await utf8.decoder.bind(response).join();
      return _decodeOrThrow(response.statusCode, text);
    } on SocketException catch (e) {
      throw classifySocketError(e.message);
    } finally {
      client.close(force: true);
    }
  }

  Map<String, dynamic> _decodeOrThrow(int status, String text) {
    if (status == 401 || status == 403) throw const UnauthorizedError();
    if (status == 404) throw const NotFoundError();
    if (status >= 500) throw const GatewayError();
    if (text.isEmpty) return {};
    try {
      return jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      throw const GenericError();
    }
  }
}