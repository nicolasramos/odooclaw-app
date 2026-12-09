import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'core/gateway_client.dart';
import 'data/models.dart';
import 'router.dart';
import 'data/odoo_auth.dart';
import 'data/token_store.dart';
import 'features/artifacts/artifact_list_controller.dart';
import 'features/chat/chat_controller.dart';
import 'features/jobs/job_list_controller.dart';
import 'features/onboarding/onboarding_controller.dart';
import 'features/sessions/session_list_controller.dart';

/// The single wiring point of the app (NRA-6112 review: screens must
/// watch these providers, never re-declare stubs inside feature files).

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

  /// Replaces the in-memory session after a silent renewal (CA5).
  void replace(ServerSession session) {
    state = session;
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

/// The Odoo auth client, rebuilt with the URL the user typed during
/// onboarding (D2 step 1).
final odooAuthProvider = Provider<OdooAuth>((ref) {
  final url = ref.watch(onboardingUrlProvider);
  return OdooAuth(odooUrl: url);
});

/// The Odoo URL typed in the onboarding form (kept so the auth provider
/// and the embedded webview see the same value).
final onboardingUrlProvider = StateProvider<String>((ref) => '');

/// Session list controller, wired to the gateway client.
final sessionListControllerProvider =
    StateNotifierProvider<SessionListController, SessionListState>(
  (ref) => SessionListController(ref.watch(gatewayClientProvider)),
);

/// Artifact list controller factory (one per session).
final artifactListControllerProvider = StateNotifierProvider.family<
    ArtifactListController, ArtifactListState, String>(
  (ref, sessionId) =>
      ArtifactListController(ref.watch(gatewayClientProvider), sessionId),
);

/// Job list controller factory (one per session).
final jobListControllerProvider =
    StateNotifierProvider.family<JobListController, JobListState, String>(
  (ref, sessionId) =>
      JobListController(ref.watch(gatewayClientProvider), sessionId),
);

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

/// CA5 recovery loop (NRA-6168 round 2): a 401 re-bootstraps ONCE with
/// the remembered Odoo cookie; if the cookie is dead too, the session is
/// cleared and the UI asks for the password again. The password is never
/// stored, so a dead Odoo session ends at the onboarding screen.
class SessionRecovery {
  SessionRecovery({
    required this.tokenStore,
    required this.odooAuth,
    required this.onSession,
    required this.onSignedOut,
  });

  final TokenStore tokenStore;
  final OdooAuth odooAuth;
  final void Function(ServerSession session) onSession;
  final void Function() onSignedOut;

  bool _renewing = false;

  /// Attempts one silent bootstrap renewal. Returns true when a fresh
  /// session was persisted and pushed to [onSession].
  Future<bool> renew() async {
    if (_renewing) return false;
    _renewing = true;
    try {
      final current = await tokenStore.load();
      if (current == null) {
        onSignedOut();
        return false;
      }
      final json = await odooAuth.bootstrap(
        cookie: current.sessionIdCookie,
        db: null,
      );
      final bootstrap = BootstrapResult.fromMap(json);
      await tokenStore.save(
        odooUrl: current.odooUrl,
        gatewayUrl: bootstrap.gatewayUrl,
        token: bootstrap.token,
        expiresAt: bootstrap.expiresAt,
        sessionIdCookie: current.sessionIdCookie,
        uid: bootstrap.userId,
      );
      final renewed = await tokenStore.load();
      if (renewed == null) {
        onSignedOut();
        return false;
      }
      onSession(renewed);
      return true;
    } catch (_) {
      // Cookie dead or gateway unreachable: the user must re-authenticate.
      await tokenStore.clear();
      onSignedOut();
      return false;
    } finally {
      _renewing = false;
    }
  }
}

final sessionRecoveryProvider = Provider<SessionRecovery>((ref) {
  return SessionRecovery(
    tokenStore: ref.watch(tokenStoreProvider),
    odooAuth: ref.watch(odooAuthProvider),
    onSession: (session) => ref
        .read(serverSessionProvider.notifier)
        .replace(session),
    onSignedOut: () =>
        ref.read(serverSessionProvider.notifier).clear(),
  );
});

/// The app router, one per container (NRA-6112 E2E round 3: the deep-link
/// delivery needs a consumer of the router; tests inject their own).
final appRouterProvider = Provider<GoRouter>((ref) => AppRouter.create());
