import 'dart:convert';

/// Abstraction over the platform secure storage (Keystore/Keychain).
///
/// The real implementation wraps `flutter_secure_storage`; tests use an
/// in-memory fake. The app never sees the password through this store
/// (D2): it is exchanged once at login and never persisted.
abstract class SecureStore {
  Future<void> write({required String key, required String value});
  Future<String?> read({required String key});
  Future<void> delete({required String key});
}

/// Everything the app remembers between launches (D2, CA2).
///
/// The password is deliberately absent: it is exchanged once at login and
/// never stored. Renewal is driven by [createdAt] + [expiresAt] (D2 step 3).
class ServerSession {
  const ServerSession({
    required this.odooUrl,
    required this.gatewayUrl,
    required this.token,
    required this.expiresAt,
    required this.sessionIdCookie,
    required this.uid,
    required this.createdAt,
  });

  final String odooUrl;
  final String gatewayUrl;
  final String token;
  final DateTime expiresAt;
  final String sessionIdCookie;
  final String uid;
  final DateTime createdAt;

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  /// Renewal point: 80% of the token's life has elapsed (D2 step 3).
  bool needsRenewal() {
    final now = DateTime.now();
    if (now.isAfter(expiresAt)) return true;
    final life = expiresAt.difference(createdAt);
    if (life <= Duration.zero) return true;
    return now.difference(createdAt) >= (life * 0.8);
  }

  Map<String, dynamic> toJson() => {
        'odooUrl': odooUrl,
        'gatewayUrl': gatewayUrl,
        'token': token,
        'expiresAt': expiresAt.millisecondsSinceEpoch,
        'sessionIdCookie': sessionIdCookie,
        'uid': uid,
        'createdAt': createdAt.millisecondsSinceEpoch,
      };

  static ServerSession fromJson(Map<String, dynamic> json) => ServerSession(
        odooUrl: json['odooUrl'] as String,
        gatewayUrl: json['gatewayUrl'] as String,
        token: json['token'] as String,
        expiresAt: DateTime.fromMillisecondsSinceEpoch(json['expiresAt'] as int),
        sessionIdCookie: json['sessionIdCookie'] as String,
        uid: json['uid'] as String,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          json['createdAt'] as int? ?? json['expiresAt'] as int,
        ),
      );
}

/// Persists the remembered server + token (CA2: server yes, password never).
class TokenStore {
  TokenStore(this._store);

  static const _key = 'odooclaw_session';

  final SecureStore _store;

  Future<void> save({
    required String odooUrl,
    required String gatewayUrl,
    required String token,
    required DateTime expiresAt,
    required String sessionIdCookie,
    required String uid,
    DateTime? createdAt,
  }) async {
    final session = ServerSession(
      odooUrl: odooUrl,
      gatewayUrl: gatewayUrl,
      token: token,
      expiresAt: expiresAt,
      sessionIdCookie: sessionIdCookie,
      uid: uid,
      createdAt: createdAt ?? DateTime.now(),
    );
    await _store.write(key: _key, value: jsonEncode(session.toJson()));
  }

  Future<ServerSession?> load() async {
    final raw = await _store.read(key: _key);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return ServerSession.fromJson(json);
    } catch (_) {
      // Corrupt storage: treat as logged out rather than crash.
      return null;
    }
  }

  Future<void> clear() => _store.delete(key: _key);
}