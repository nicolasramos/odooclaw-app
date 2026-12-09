
import 'package:flutter_riverpod/legacy.dart';

import '../../core/errors.dart';
import '../../core/gateway_client.dart';
import '../../data/models.dart';

sealed class SessionListState {
  const SessionListState();
}

class SessionListLoading extends SessionListState {
  const SessionListLoading();
}

class SessionListLoaded extends SessionListState {
  const SessionListLoaded(this.sessions);

  final List<Session> sessions;
}

class SessionListError extends SessionListState {
  const SessionListError(this.error);

  /// The typed error so the UI can pick the right localized message
  /// (NRA-6166 round 2 — `e.toString()` leaked raw exceptions).
  final AppError error;

  String get message => error.message;
}

/// Loads the session list (spec §5.3). Sessions arrive sorted by the
/// gateway (most recent first); the app does not re-sort.
class SessionListController extends StateNotifier<SessionListState> {
  SessionListController(this._client) : super(const SessionListLoading());

  final GatewayClient _client;

  Future<void> refresh() async {
    state = const SessionListLoading();
    try {
      final sessions = await _client.fetchSessions();
      state = SessionListLoaded(sessions);
    } catch (e) {
      state = SessionListError(e is AppError ? e : GenericError());
    }
  }
}
