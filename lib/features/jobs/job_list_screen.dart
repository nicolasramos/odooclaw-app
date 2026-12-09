import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import 'job_list_controller.dart';

/// Tareas programadas de la sesión (spec §5.5): listar, crear y pausar.
class JobListScreen extends ConsumerWidget {
  const JobListScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(jobListControllerProvider(sessionId));
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context)!.jobs)),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showCreateDialog(context, ref),
        child: const Icon(Icons.add),
      ),
      body: switch (state) {
        JobListLoading() => const Center(child: CircularProgressIndicator()),
        JobListError(:final message) => Center(child: Text(message)),
        JobListLoaded(:final jobs) => jobs.isEmpty
            ? Center(child: Text(AppLocalizations.of(context)!.noJobs))
            : ListView.separated(
                itemCount: jobs.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final job = jobs[index];
                  return ListTile(
                    title: Text(job.name),
                    subtitle: Text(_subtitle(context, job)),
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

  String _subtitle(BuildContext context, Job job) {
    final l10n = AppLocalizations.of(context)!;
    final schedule = switch (job.scheduleKind) {
      'at' => l10n.once,
      'every' => l10n.every(job.everyMs ?? 0),
      'expr' => job.scheduleExpr ?? '',
      _ => '',
    };
    return [
      if (schedule.isNotEmpty) schedule,
      if (!job.enabled) l10n.paused,
    ].join(' · ');
  }

  void _showCreateDialog(BuildContext context, WidgetRef ref) {
    final nameController = TextEditingController();
    final messageController = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalizations.of(dialogContext)!.newJob),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: InputDecoration(
                  labelText: AppLocalizations.of(dialogContext)!.jobNameLabel),
            ),
            TextField(
              controller: messageController,
              decoration: InputDecoration(
                  labelText: AppLocalizations.of(dialogContext)!.jobMessageLabel),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(AppLocalizations.of(dialogContext)!.cancel),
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
            child: Text(AppLocalizations.of(dialogContext)!.create),
          ),
        ],
      ),
    );
  }
}