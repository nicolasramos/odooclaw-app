/// Runtime configuration (CA1: one build, configuration at runtime).
///
/// No secrets here: the server URL, gateway URL and token live in the
/// secure storage (TokenStore), not compiled into the app. This file only
/// holds constants that are the same for every client.
class Environment {
  const Environment._();

  /// Timeout for gateway requests.
  static const gatewayTimeout = Duration(seconds: 30);

  /// Timeout for Odoo requests.
  static const odooTimeout = Duration(seconds: 20);

  /// Deep-link scheme (D9).
  static const deepLinkScheme = 'odoooclaw';

  /// Audio recording sample rate for voice input (D5).
  static const recordSampleRate = 16000;

  /// Artifact content truncation threshold, mirrored from the gateway
  /// (D7): above this the gateway sets content_truncated and the app
  /// opens the record in embedded Odoo instead.
  static const artifactMaxBytes = 64 * 1024;
}