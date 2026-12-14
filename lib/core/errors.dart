/// Error taxonomy for the app (spec §8 negative tests).
library;

/// Each error maps to a distinct user-facing behaviour: a wrong password
/// must NOT look like a dead gateway, and a 401 must trigger the silent
/// bootstrap retry (CA5) instead of a generic failure.
sealed class AppError implements Exception {
  const AppError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 401/403: token invalid or expired. The app retries bootstrap once
/// (CA5) and, if that fails, asks for the password again.
class UnauthorizedError extends AppError {
  const UnauthorizedError([super.message = 'Sesión caducada']);
}

/// 404: the resource is gone.
class NotFoundError extends AppError {
  const NotFoundError([super.message = 'No encontrado']);
}

/// 5xx or gateway unreachable: retry with backoff (CA14).
class GatewayError extends AppError {
  const GatewayError([super.message = 'El gateway no responde']);
}

/// Socket-level failure (no route, timeout, refused).
class NetworkError extends AppError {
  const NetworkError([super.message = 'Sin conexión']);
}

/// Wrong Odoo credentials (AccessDenied).
class CredentialsError extends AppError {
  const CredentialsError([super.message = 'Credenciales incorrectas']);
}

/// Odoo has no database for this host: ask the user for the db name.
class DatabaseMissingError extends AppError {
  const DatabaseMissingError([super.message = 'Falta el nombre de la base de datos']);
}

/// The typed Odoo URL is not HTTPS (NRA-6112 round 7, human triage
/// 2026-12-10). Rejected at onboarding BEFORE any network call, so the
/// platform network config can block cleartext globally.
class InsecureUrlError extends AppError {
  const InsecureUrlError([super.message = 'La URL debe usar HTTPS']);
}

/// Anything else.
class GenericError extends AppError {
  const GenericError([super.message = 'Error inesperado']);
}

/// Maps an HTTP status code to the app error taxonomy.
AppError classifyHttpError(int statusCode, String body) {
  if (statusCode == 401 || statusCode == 403) return const UnauthorizedError();
  if (statusCode == 404) return const NotFoundError();
  if (statusCode >= 500) return const GatewayError();
  return GenericError();
}

/// Maps a socket-level error message to the app error taxonomy.
AppError classifySocketError(String message) => const NetworkError();

/// Maps an Odoo `/web/session/authenticate` failure.
///
/// [isAccessDenied] comes from the Odoo error code, [dbMissing] from the
/// "Database undefined" family. Order matters: a wrong password on a
/// host without db must not be reported as a credentials error.
AppError classifyOdooAuthError({
  required bool isAccessDenied,
  required bool dbMissing,
  required String message,
}) {
  if (dbMissing) return const DatabaseMissingError();
  if (isAccessDenied) return const CredentialsError();
  return const NetworkError();
}