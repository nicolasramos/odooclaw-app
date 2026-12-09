/// Deep-link parsing for `odoooclaw://` (D9, CA13).
///
/// The push notification carries `{session_id}`; with the app cold the
/// link must open THAT thread, not the list. An unknown id still opens
/// the session screen, which shows a "not found" notice (the list would
/// hide the error).
///
/// SAFETY (NRA-6112 review): the id lands in a URL path built by
/// [GatewayClient]. A decoded id containing `/`, `?`, `#` or control
/// characters is a path-injection attempt and falls back to the session
/// list; malformed percent-encoding never throws.

sealed class DeepLink {
  const DeepLink();
}

/// `odoooclaw://session/{id}` — open this thread.
class SessionDeepLink extends DeepLink {
  const SessionDeepLink(this.sessionId);

  final String sessionId;
}

/// Fallback: open the session list.
class SessionListDeepLink extends DeepLink {
  const SessionListDeepLink();
}

final _sessionPattern = RegExp(r'^odoooclaw://session/([^/?#]+)$');

/// True when [id] is safe to interpolate into a URL path: non-empty, no
/// path/query/fragment separators, no control characters.
bool isSafeSessionId(String id) {
  if (id.isEmpty) return false;
  for (final codeUnit in id.codeUnits) {
    if (codeUnit < 0x20 || codeUnit == 0x7f) return false;
  }
  return !id.contains('/') &&
      !id.contains('?') &&
      !id.contains('#') &&
      !id.contains('\\');
}

/// Parses a deep-link URI; unknown, malformed or unsafe links fall back
/// to the session list (never crash on a weird notification payload).
DeepLink parseDeepLink(String uri) {
  final match = _sessionPattern.firstMatch(uri);
  if (match != null) {
    String decoded;
    try {
      decoded = Uri.decodeComponent(match.group(1)!);
    } on FormatException catch (_) {
      return const SessionListDeepLink();
    } on ArgumentError {
      // Dart throws ArgumentError (not FormatException) on invalid URL
      // encoding in some versions; never crash on a weird payload.
      return const SessionListDeepLink();
    }
    if (isSafeSessionId(decoded)) return SessionDeepLink(decoded);
  }
  return const SessionListDeepLink();
}

/// Builds the deep link for a session id.
Uri buildSessionLink(String sessionId) =>
    Uri.parse('odoooclaw://session/${Uri.encodeComponent(sessionId)}');