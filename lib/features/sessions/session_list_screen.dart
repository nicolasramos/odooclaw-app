import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import 'session_list_controller.dart';

/// Menú de sesiones (spec §5.3): asunto, documento, estado y último
/// mensaje; al abrir una, su hilo.
class SessionListScreen extends ConsumerStatefulWidget {
  const SessionListScreen({super.key});

  @override
  ConsumerState<SessionListScreen> createState() => _SessionListScreenState();
}

class _SessionListScreenState extends ConsumerState<SessionListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  /// Loads the list and, when the remembered token needs renewal
  /// (80% rule) or the gateway answers 401, runs the CA5 loop: one
  /// silent bootstrap renewal, else ask for the password again.
  Future<void> _bootstrap() async {
    // Wait for the bootstrap to publish the remembered session (main()
    // loads it before the first frame, but the provider may still be
    // settling in tests and on slow devices).
    for (var attempt = 0; attempt < 10; attempt++) {
      if (ref.read(serverSessionProvider) != null) break;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    final session = ref.read(serverSessionProvider);
    if (session == null) {
      // CA1: no remembered session — the user must connect (CA2).
      if (mounted) context.go('/onboarding');
      return;
    }
    if (session.needsRenewal()) {
      final renewed =
          await ref.read(sessionRecoveryProvider).renew();
      if (!renewed) return; // signed out: the gate shows onboarding
    }
    await _load();
  }

  Future<void> _load() async {
    final controller =
        ref.read(sessionListControllerProvider.notifier);
    await controller.refresh();
    final state = ref.read(sessionListControllerProvider);
    if (state is SessionListError && state.error is UnauthorizedError) {
      // CA5: token rejected — one silent renewal, then re-load once.
      final renewed = await ref.read(sessionRecoveryProvider).renew();
      if (renewed) await controller.refresh();
    }
    // Spec §5.2 (NRA-6166 round 2): the CHAT is the home screen. When
    // the app opens at /home with threads, open the latest one; the
    // list stays one tap away (the app bar menu).
    if (mounted &&
        ModalRoute.of(context)?.settings.name == '/home' &&
        state is SessionListLoaded &&
        state.sessions.isNotEmpty) {
      context.go('/sessions/${state.sessions.first.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sessionListControllerProvider);
    final l10n = AppLocalizations.of(context)!;
    return _buildBody(context, ref, state, l10n);
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    SessionListState state,
    AppLocalizations l10n,
  ) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.sessions),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                ref.read(sessionListControllerProvider.notifier).refresh(),
          ),
        ],
      ),
      body: switch (state) {
        SessionListLoading() => const Center(child: CircularProgressIndicator()),
        SessionListError(:final error) => Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(_errorText(l10n, error)),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => ref
                      .read(sessionListControllerProvider.notifier)
                      .refresh(),
                  child: Text(AppLocalizations.of(context)!.connect),
                ),
              ],
            ),
          ),
        SessionListLoaded(:final sessions) => sessions.isEmpty
            ? Center(child: Text(l10n.noSessions))
            : RefreshIndicator(
                onRefresh: () =>
                    ref.read(sessionListControllerProvider.notifier).refresh(),
                child: ListView.separated(
                  itemCount: sessions.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final session = sessions[index];
                    return ListTile(
                      title: Text(session.subject.isEmpty
                          ? AppLocalizations.of(context)!.noSubject
                          : session.subject),
                      subtitle: Text(_subtitle(session)),
                      trailing: _StateBadge(state: session.state),
                      onTap: () => context.go('/sessions/${session.id}'),
                    );
                  },
                ),
              ),
      },
    );
  }

  /// Localized error text by typed error (NRA-6166 round 2 — the ARB
  /// keys badCredentials/dbMissing/gatewayDown/sessionExpired exist for
  /// exactly this; raw `e.toString()` was the old leak).
  String _errorText(AppLocalizations l10n, AppError error) => switch (error) {
        CredentialsError() => l10n.badCredentials,
        DatabaseMissingError() => l10n.dbMissing,
        UnauthorizedError() => l10n.sessionExpired,
        NotFoundError() => l10n.notFound,
        GatewayError() => l10n.gatewayDown,
        NetworkError() => l10n.noConnection,
        _ => l10n.incompleteResponse,
      };

  String _subtitle(Session session) {
    final parts = <String>[
      if (session.document.isNotEmpty) session.document,
      if (session.lastMessage.isNotEmpty) session.lastMessage,
    ];
    return parts.join(' · ');
  }
}

class _StateBadge extends StatelessWidget {
  const _StateBadge({required this.state});

  final String state;

  @override
  Widget build(BuildContext context) {
    if (state.isEmpty) return const SizedBox.shrink();
    final color = switch (state) {
      'open' => Colors.green,
      'pending' => Colors.orange,
      _ => Colors.grey,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Color.alphaBlend(color.withValues(alpha: 0.15), Colors.transparent),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        state,
        style: TextStyle(fontSize: 12, color: color),
      ),
    );
  }
}