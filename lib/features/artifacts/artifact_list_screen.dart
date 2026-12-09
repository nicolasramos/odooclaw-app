import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import 'artifact_list_controller.dart';

/// Artefactos de la sesión (spec §5.4): lista con metadatos y visor.
class ArtifactListScreen extends ConsumerWidget {
  const ArtifactListScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(artifactListControllerProvider(sessionId));
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context)!.artifacts)),
      body: switch (state) {
        ArtifactListLoading() => const Center(child: CircularProgressIndicator()),
        ArtifactListError(:final message) => Center(child: Text(message)),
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
                      '/sessions/$sessionId/artifacts/${artifact.id}',
                    ),
                  );
                },
              ),
      },
    );
  }

  String _subtitle(Artifact artifact) {
    final parts = <String>[
      if (artifact.artifactType.isNotEmpty) artifact.artifactType,
      if (artifact.hasRecord) '${artifact.recordModel}#${artifact.recordResId}',
    ];
    return parts.join(' · ');
  }
}