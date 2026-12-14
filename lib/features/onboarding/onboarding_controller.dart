
import 'package:flutter_riverpod/legacy.dart';
import '../../core/errors.dart';
import '../../core/url_policy.dart';
import '../../data/models.dart';
import '../../data/odoo_auth.dart';
import '../../data/token_store.dart';

/// State of the onboarding flow (D2, CA1, CA2).
class OnboardingState {
  const OnboardingState({this.isLoading = false, this.error});

  final bool isLoading;

  /// The typed error so the screen can localize it (NRA-6166 round 2 —
  /// the raw `e.toString()` leaked exception text to the user).
  final AppError? error;

  OnboardingState copyWith({bool? isLoading, AppError? error}) =>
      OnboardingState(
        isLoading: isLoading ?? this.isLoading,
        error: error,
      );
}

/// Drives the three-step login (D2): authenticate → bootstrap → persist.
class OnboardingController extends StateNotifier<OnboardingState> {
  OnboardingController({required this.odooAuth, required this.tokenStore})
      : super(const OnboardingState());

  final OdooAuth odooAuth;
  final TokenStore tokenStore;

  /// Step 1 + 2 + 3. The password is used once and never stored (CA2).
  ///
  /// HTTPS-only gate (NRA-6112 round 7, human triage 2026-12-10): a
  /// non-HTTPS Odoo URL is rejected with [InsecureUrlError] BEFORE any
  /// network call, so the platform network config can block cleartext.
  Future<BootstrapResult?> login({
    required String odooUrl,
    required String login,
    required String password,
    String? db,
  }) async {
    if (!isSecureUrl(odooUrl)) {
      state = OnboardingState(error: const InsecureUrlError());
      return null;
    }
    state = state.copyWith(isLoading: true, error: null);
    try {
      final auth = await odooAuth.authenticate(
        login: login,
        password: password,
        db: db,
      );
      final bootstrapJson = await odooAuth.bootstrap(
        cookie: auth.cookie,
        db: auth.db.isEmpty ? db : auth.db,
      );
      final bootstrap = BootstrapResult.fromMap(bootstrapJson);
      await tokenStore.save(
        odooUrl: odooUrl,
        gatewayUrl: bootstrap.gatewayUrl,
        token: bootstrap.token,
        expiresAt: bootstrap.expiresAt,
        sessionIdCookie: auth.cookie,
        uid: bootstrap.userId,
      );
      state = state.copyWith(isLoading: false);
      return bootstrap;
    } catch (e) {
      state = OnboardingState(
        error: e is AppError ? e : const GenericError(),
      );
      return null;
    }
  }
}
