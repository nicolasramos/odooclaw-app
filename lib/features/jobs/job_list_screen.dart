import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import 'job_list_controller.dart';

/// Tareas programadas de la sesión (spec §5.5): listar, crear y pausar.
class JobListScreen extends ConsumerStatefulWidget {
  const JobListScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  ConsumerState<JobListScreen> createState() => _JobListScreenState();
}

class _JobListScreenState extends ConsumerState<JobListScreen> {
  @override
  void initState() {
    super.initState();
    // The list must actually load (NRA-6166 round 2).
    WidgetsBinding.instance.addPostFrameCallback(
      (_) =>
          ref.read(jobListControllerProvider(widget.sessionId).notifier).load(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(jobListControllerProvider(widget.sessionId));
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context)!.jobs)),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showCreateDialog(context, ref),
        child: const Icon(Icons.add),
      ),
      body: switch (state) {
        JobListLoading() => const Center(child: CircularProgressIndicator()),
        JobListError(:final error) => Center(
            child: Text(_errorText(l10n, error))),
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
                          .read(
                              jobListControllerProvider(widget.sessionId)
                                  .notifier)
                          .toggle(job, enabled),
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
                  .read(
                      jobListControllerProvider(widget.sessionId).notifier)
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