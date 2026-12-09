import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import 'job_list_controller.dart';

/// Tareas programadas de la sesión (spec §5.5): listar, crear y pausar.
class JobListScreen extends ConsumerWidget {
  const JobListScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(jobListControllerProvider(sessionId));
    return Scaffold(
      appBar: AppBar(title: const Text('Tareas')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showCreateDialog(context, ref),
        child: const Icon(Icons.add),
      ),
      body: switch (state) {
        JobListLoading() => const Center(child: CircularProgressIndicator()),
        JobListError(:final message) => Center(child: Text(message)),
        JobListLoaded(:final jobs) => jobs.isEmpty
            ? const Center(child: Text('Sin tareas programadas'))
            : ListView.separated(
                itemCount: jobs.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final job = jobs[index];
                  return ListTile(
                    title: Text(job.name),
                    subtitle: Text(_subtitle(job)),
                    trailing: Switch(
                      value: job.enabled,
                      onChanged: (enabled) => ref
                          .read(jobListControllerProvider(sessionId).notifier)
                          .toggle(job, enabled),
                    ),
                  );
                },
              ),
      },
    );
  }

  String _subtitle(Job job) {
    final schedule = switch (job.scheduleKind) {
      'at' => 'una vez',
      'every' => 'cada ${job.everyMs} ms',
      'expr' => job.scheduleExpr ?? '',
      _ => '',
    };
    return [
      if (schedule.isNotEmpty) schedule,
      if (!job.enabled) 'pausada',
    ].join(' · ');
  }

  void _showCreateDialog(BuildContext context, WidgetRef ref) {
    final nameController = TextEditingController();
    final messageController = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Nueva tarea'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            TextField(
              controller: messageController,
              decoration: const InputDecoration(labelText: 'Mensaje'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              ref
                  .read(jobListControllerProvider(sessionId).notifier)
                  .create(
                    name: nameController.text,
                    message: messageController.text,
                  );
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Crear'),
          ),
        ],
      ),
    );
  }
}