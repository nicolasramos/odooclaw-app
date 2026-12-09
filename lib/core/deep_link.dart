/// Deep-link parsing for `odoooclaw://` (D9, CA13).
///
/// The push notification carries `{session_id}`; with the app cold the
/// link must open THAT thread, not the list. An unknown id still opens
/// the session screen, which shows a "not found" notice (the list would
/// hide the error).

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

final _sessionPattern = RegExp(r'^odoooclaw://session/([^/]+)$');

/// Parses a deep-link URI; unknown or malformed links fall back to the
/// session list (never crash on a weird notification payload).
DeepLink parseDeepLink(String uri) {
  final match = _sessionPattern.firstMatch(uri);
  if (match != null) {
    return SessionDeepLink(Uri.decodeComponent(match.group(1)!));
  }
  return const SessionListDeepLink();
}

/// Builds the deep link for a session id.
Uri buildSessionLink(String sessionId) =>
    Uri.parse('odoooclaw://session/${Uri.encodeComponent(sessionId)}');