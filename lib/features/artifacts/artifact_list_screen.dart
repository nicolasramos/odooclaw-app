import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import 'artifact_list_controller.dart';

/// Artefactos de la sesión (spec §5.4): lista con metadatos y visor.
class ArtifactListScreen extends ConsumerStatefulWidget {
  const ArtifactListScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  ConsumerState<ArtifactListScreen> createState() =>
      _ArtifactListScreenState();
}

class _ArtifactListScreenState extends ConsumerState<ArtifactListScreen> {
  @override
  void initState() {
    super.initState();
    // The list must actually load (NRA-6166 round 2 — the spinner ran
    // forever because nobody ever called load()).
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => ref
          .read(artifactListControllerProvider(widget.sessionId).notifier)
          .load(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state =
        ref.watch(artifactListControllerProvider(widget.sessionId));
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context)!.artifacts)),
      body: switch (state) {
        ArtifactListLoading() => const Center(child: CircularProgressIndicator()),
        ArtifactListError(:final error) => Center(
            child: Text(_errorText(l10n, error))),
        ArtifactListLoaded(:final artifacts) => artifacts.isEmpty
            ? Center(child: Text(AppLocalizations.of(context)!.noArtifacts))
            : ListView.separated(
                itemCount: artifacts.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final artifact = artifacts[index];
                  return ListTile(
                    leading: const Icon(Icons.description),
                    title: Text(artifact.name),
                    subtitle: Text(_subtitle(artifact)),
                    trailing: artifact.isTruncated
                        ? const Icon(Icons.compress)
                        : null,
                    onTap: () => context.go(
                      '/sessions/${widget.sessionId}/artifacts/${artifact.id}',
                    ),
                  );
                },
              ),
      },
    );
  }

  String _errorText(AppLocalizations l10n, AppError error) =>
      switch (error) {
        UnauthorizedError() => l10n.sessionExpired,
        NotFoundError() => l10n.notFound,
        GatewayError() => l10n.gatewayDown,
        NetworkError() => l10n.noConnection,
        _ => l10n.incompleteResponse,
      };

  String _subtitle(Artifact artifact) {
    final parts = <String>[
      if (artifact.artifactType.isNotEmpty) artifact.artifactType,
      if (artifact.hasRecord) '${artifact.recordModel}#${artifact.recordResId}',
    ];
    return parts.join(' · ');
  }
}