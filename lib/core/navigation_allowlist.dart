/// Navigation allowlist for the embedded Odoo webview (spec §5.6, D6,
/// CA11; NRA-6112 review).
///
/// The previous check (`request.url.startsWith(odooUrl)`) was bypassable:
/// `https://odoo.client.es.evil.com/…` starts with the allowed prefix and
/// would have phished the seeded session cookie. The rule now compares the
/// SCHEME and HOST exactly (case-insensitive), ignoring port and path.
bool isAllowedOdooNavigation(String url, String odooUrl) {
  Uri candidate;
  Uri allowed;
  try {
    candidate = Uri.parse(url);
    allowed = Uri.parse(odooUrl);
  } on FormatException {
    return false;
  }
  // data:, javascript:, file:, about: and any other scheme are rejected —
  // only the exact http/https scheme of the client's Odoo is allowed.
  if (candidate.scheme != allowed.scheme) return false;
  if (allowed.scheme != 'http' && allowed.scheme != 'https') return false;
  final candidateHost = candidate.host.toLowerCase();
  final allowedHost = allowed.host.toLowerCase();
  if (candidateHost.isEmpty || candidateHost != allowedHost) return false;
  return true;
}