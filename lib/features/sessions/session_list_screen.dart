import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import 'session_list_controller.dart';

/// Menú de sesiones (spec §5.3): asunto, documento, estado y último
/// mensaje; al abrir una, su hilo.
class SessionListScreen extends ConsumerWidget {
  const SessionListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sessionListControllerProvider);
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
        SessionListError(:final message) => Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(message),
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
            ? const Center(child: Text('Sin sesiones todavía'))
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