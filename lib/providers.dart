import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'core/gateway_client.dart';
import 'data/odoo_auth.dart';
import 'data/token_store.dart';
import 'features/chat/chat_controller.dart';
import 'features/onboarding/onboarding_controller.dart';

/// Secure storage backed by the platform Keystore/Keychain (D2).
final secureStoreProvider = Provider<SecureStore>((ref) {
  const storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  return _FlutterSecureStoreAdapter(storage);
});

class _FlutterSecureStoreAdapter implements SecureStore {
  const _FlutterSecureStoreAdapter(this._storage);

  final FlutterSecureStorage _storage;

  @override
  Future<void> write({required String key, required String value}) =>
      _storage.write(key: key, value: value);

  @override
  Future<String?> read({required String key}) => _storage.read(key: key);

  @override
  Future<void> delete({required String key}) => _storage.delete(key: key);
}

/// The token store: server + token remembered, password never (CA2).
final tokenStoreProvider = Provider<TokenStore>(
  (ref) => TokenStore(ref.watch(secureStoreProvider)),
);

/// The remembered server session, loaded at bootstrap (CA2).
final serverSessionProvider =
    StateNotifierProvider<ServerSessionNotifier, ServerSession?>(
  (ref) => ServerSessionNotifier(ref.watch(tokenStoreProvider)),
);

class ServerSessionNotifier extends StateNotifier<ServerSession?> {
  ServerSessionNotifier(this._store) : super(null);

  final TokenStore _store;

  Future<void> load() async {
    state = await _store.load();
  }

  Future<void> save({
    required String odooUrl,
    required String gatewayUrl,
    required String token,
    required DateTime expiresAt,
    required String sessionIdCookie,
    required String uid,
  }) async {
    await _store.save(
      odooUrl: odooUrl,
      gatewayUrl: gatewayUrl,
      token: token,
      expiresAt: expiresAt,
      sessionIdCookie: sessionIdCookie,
      uid: uid,
    );
    state = await _store.load();
  }

  Future<void> clear() async {
    await _store.clear();
    state = null;
  }
}

/// The gateway client, rebuilt when the token changes (D4).
final gatewayClientProvider = Provider<GatewayClient>((ref) {
  final session = ref.watch(serverSessionProvider);
  return GatewayClient(
    baseUrl: session?.gatewayUrl ?? '',
    token: session?.token ?? '',
  );
});

/// The Odoo auth client (D2 step 1).
final odooAuthProvider = Provider<OdooAuth>((ref) {
  return OdooAuth(odooUrl: '');
});

/// Onboarding controller, wired with the real dependencies (D2).
final onboardingControllerProvider =
    StateNotifierProvider<OnboardingController, OnboardingState>(
  (ref) => OnboardingController(
    odooAuth: ref.watch(odooAuthProvider),
    tokenStore: ref.watch(tokenStoreProvider),
  ),
);

/// Chat controller factory (one per session).
final chatControllerProvider = StateNotifierProvider.family<
    ChatController, ChatState, String>(
  (ref, sessionId) => ChatController(
    ref.watch(gatewayClientProvider),
    sessionId,
  ),
);