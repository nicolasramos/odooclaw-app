import 'dart:convert';
import 'dart:io';

import '../core/errors.dart';

/// Result of a successful Odoo `/web/session/authenticate` (D2 step 1).
class OdooAuthResult {
  const OdooAuthResult({
    required this.uid,
    required this.sessionId,
    required this.db,
  });

  final int uid;
  final String sessionId;
  final String db;

  /// The cookie value to seed into the embedded Odoo webview (D6).
  String get cookie => 'session_id=$sessionId';
}

/// Performs the Odoo side of the login (D2 step 1) and the bootstrap
/// (step 2, via [OdooAuth.bootstrap] against the Odoo module).
///
/// The password is used once and never stored (CA2): [authenticate] takes
/// it as a parameter and nothing keeps a reference to it.
class OdooAuth {
  OdooAuth({required this.odooUrl});

  final String odooUrl;

  static const _timeout = Duration(seconds: 20);

  /// Step 1: authenticate against Odoo.
  ///
  /// [db] is omitted first (Odoo resolves the database by host); it is
  /// only sent when the user typed one because the host is ambiguous.
  Future<OdooAuthResult> authenticate({
    required String login,
    required String password,
    String? db,
  }) async {
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final request =
          await client.postUrl(Uri.parse('$odooUrl/web/session/authenticate'));
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode({
        'jsonrpc': '2.0',
        'method': 'call',
        'params': {
          if (db != null) 'db': db,
          'login': login,
          'password': password,
        },
      }));
      final response = await request.close().timeout(_timeout);
      final text = await utf8.decoder.bind(response).join();
      return _parseAuthResponse(text);
    } on SocketException catch (e) {
      throw classifySocketError(e.message);
    } finally {
      client.close(force: true);
    }
  }

  OdooAuthResult _parseAuthResponse(String text) {
    Map<String, dynamic> json;
    try {
      json = jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      throw const GenericError();
    }
    final error = json['error'];
    if (error is Map<String, dynamic>) {
      final message = error['message'] as String? ?? '';
      final dbMissing = message.toLowerCase().contains('database');
      throw classifyOdooAuthError(
        isAccessDenied: true,
        dbMissing: dbMissing,
        message: message,
      );
    }
    final result = json['result'];
    if (result is! Map<String, dynamic>) {
      throw const GenericError();
    }
    final uid = result['uid'];
    if (uid is! int || uid == 0) {
      // uid 0 means the credentials were rejected without an error object.
      throw const CredentialsError();
    }
    return OdooAuthResult(
      uid: uid,
      sessionId: result['session_id'] as String? ?? '',
      db: result['db'] as String? ?? '',
    );
  }

  /// Step 2: bootstrap against the Odoo module (NRA-6107), carrying the
  /// session cookie. Returns the gateway URL + short-lived token.
  Future<Map<String, dynamic>> bootstrap({
    required String cookie,
    String? db,
  }) async {
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final request =
          await client.postUrl(Uri.parse('$odooUrl/odooclaw/app/bootstrap'));
      request.headers.set(HttpHeaders.cookieHeader, cookie);
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode({if (db != null) 'db': db}));
      final response = await request.close().timeout(_timeout);
      final text = await utf8.decoder.bind(response).join();
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const UnauthorizedError();
      }
      if (text.isEmpty) return {};
      return jsonDecode(text) as Map<String, dynamic>;
    } on SocketException catch (e) {
      throw classifySocketError(e.message);
    } finally {
      client.close(force: true);
    }
  }
}