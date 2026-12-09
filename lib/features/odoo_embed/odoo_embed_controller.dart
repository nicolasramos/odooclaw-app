import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../data/token_store.dart';

/// Holds the remembered server session for the UI (CA2).
///
/// The real value is loaded from [TokenStore] at app bootstrap and pushed
/// into this provider; tests and the fake-gateway flow can set it
/// directly.
final serverSessionProvider = StateProvider<ServerSession?>((ref) => null);

/// Convenience: the Odoo URL of the current session, or null.
final odooUrlProvider = Provider<String?>((ref) {
  return ref.watch(serverSessionProvider)?.odooUrl;
});