import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'package:go_router/go_router.dart';

import '../../core/errors.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../data/models.dart';

/// Visor de artefactos (spec §5.4, D7).
///
/// CA8: el contenido se pinta con JavaScript DESHABILITADO y sin acceso
/// a red: un artefacto es dato, nunca código que corre.
/// CA7: «ver registro» abre el Odoo embebido en ese registro.
class ArtifactViewerScreen extends ConsumerStatefulWidget {
  const ArtifactViewerScreen({
    super.key,
    required this.sessionId,
    required this.artifactId,
  });

  final String sessionId;
  final int artifactId;

  @override
  ConsumerState<ArtifactViewerScreen> createState() =>
      _ArtifactViewerScreenState();
}

class _ArtifactViewerScreenState extends ConsumerState<ArtifactViewerScreen> {
  Artifact? _artifact;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final l10n = AppLocalizations.of(context)!;
    try {
      final client = ref.read(gatewayClientProvider);
      final artifacts = await client.fetchArtifacts(widget.sessionId);
      final match = artifacts.where((a) => a.id == widget.artifactId);
      setState(() {
        _artifact = match.isEmpty ? null : match.first;
        if (_artifact == null) _error = l10n.artifactNotFound;
      });
    } catch (e) {
      // Localized by typed error (NRA-6112 E2E round 3 residual — the
      // other five screens already map AppError to ARB keys).
      final error = e is AppError ? e : const GenericError();
      setState(() => _error = _errorText(l10n, error));
    }
  }

  String _errorText(AppLocalizations l10n, AppError error) =>
      switch (error) {
        UnauthorizedError() => l10n.sessionExpired,
        NotFoundError() => l10n.notFound,
        GatewayError() => l10n.gatewayDown,
        NetworkError() => l10n.noConnection,
        _ => l10n.incompleteResponse,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_artifact?.name ?? AppLocalizations.of(context)!.artifactLabel),
        actions: [
          if (_artifact?.hasRecord ?? false)
            IconButton(
              icon: const Icon(Icons.open_in_new),
              tooltip: AppLocalizations.of(context)!.viewRecord,
              onPressed: () => _openRecord(context),
            ),
        ],
      ),
      body: switch (_artifact) {
        null => Center(
            child: Text(_error ?? AppLocalizations.of(context)!.loading)),
        final artifact => _ArtifactView(artifact: artifact),
      },
    );
  }

  void _openRecord(BuildContext context) {
    // CA7 (NRA-6166 round 2): the record context (model + res_id) is
    // carried into the embedded Odoo so the user lands ON the record,
    // not on a bare session.
    final artifact = _artifact;
    if (artifact == null || !artifact.hasRecord) return;
    context.push(
      '/sessions/${widget.sessionId}/odoo'
      '?model=${Uri.encodeComponent(artifact.recordModel!)}'
      '&resId=${artifact.recordResId}',
    );
  }
}

class _ArtifactView extends StatefulWidget {
  const _ArtifactView({required this.artifact});

  final Artifact artifact;

  @override
  State<_ArtifactView> createState() => _ArtifactViewState();
}

class _ArtifactViewState extends State<_ArtifactView> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      // D7/CA8: JavaScript disabled — a `<script>` tag shows as text,
      // never runs.
      ..setJavaScriptMode(JavaScriptMode.disabled)
      ..loadRequest(
        Uri.dataFromString(
          widget.artifact.contentHtml,
          mimeType: 'text/html',
          encoding: utf8,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return WebViewWidget(controller: _controller);
  }
}