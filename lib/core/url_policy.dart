/// HTTPS-only policy for user-entered Odoo URLs (NRA-6112 round 7,
/// human triage decision 2026-12-10: «Red: HTTPS obligatorio»).
library;

/// Returns true only for well-formed `https://host[:port][/...]` URLs.
///
/// The client's Odoo host is learned at RUNTIME (CA1: one build, no
/// per-client config), so the app cannot whitelist hosts statically.
/// Instead it refuses every non-HTTPS URL at onboarding with a clear
/// error ([InsecureUrlError]), which is what allows the platform
/// network config to block cleartext globally
/// (`cleartextTrafficPermitted="false"`).
///
/// Rules:
/// - the trimmed input must parse as a URI;
/// - the scheme must be exactly `https` (Dart lowercases the scheme, so
///   `HTTPS://` is accepted);
/// - the host must be non-empty (`https://` alone is rejected).
bool isSecureUrl(String raw) {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null) return false;
  return uri.scheme == 'https' && uri.host.isNotEmpty;
}