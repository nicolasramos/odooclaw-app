
import 'package:flutter_riverpod/legacy.dart';

import '../../core/errors.dart';
import '../../core/gateway_client.dart';
import '../../data/models.dart';

sealed class ArtifactListState {
  const ArtifactListState();
}

class ArtifactListLoading extends ArtifactListState {
  const ArtifactListLoading();
}

class ArtifactListLoaded extends ArtifactListState {
  const ArtifactListLoaded(this.artifacts);

  final List<Artifact> artifacts;
}

class ArtifactListError extends ArtifactListState {
  const ArtifactListError(this.error);

  final AppError error;

  String get message => error.message;
}

class ArtifactListController extends StateNotifier<ArtifactListState> {
  ArtifactListController(this._client, this.sessionId)
      : super(const ArtifactListLoading());

  final GatewayClient _client;
  final String sessionId;

  Future<void> load() async {
    state = const ArtifactListLoading();
    try {
      final artifacts = await _client.fetchArtifacts(sessionId);
      state = ArtifactListLoaded(artifacts);
    } catch (e) {
      state = ArtifactListError(e is AppError ? e : GenericError());
    }
  }
}
