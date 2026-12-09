import 'package:flutter_riverpod/legacy.dart';

import '../../core/gateway_client.dart';
import '../../core/job_schedule.dart';
import '../../data/models.dart';

sealed class JobListState {
  const JobListState();
}

class JobListLoading extends JobListState {
  const JobListLoading();
}

class JobListLoaded extends JobListState {
  const JobListLoaded(this.jobs);

  final List<Job> jobs;
}

class JobListError extends JobListState {
  const JobListError(this.message);

  final String message;
}

/// Lists, creates and pauses the session's jobs (spec §5.5, CA9, CA10).
class JobListController extends StateNotifier<JobListState> {
  JobListController(this._client, this.sessionId)
      : super(const JobListLoading());

  final GatewayClient _client;
  final String sessionId;

  Future<void> load() async {
    state = const JobListLoading();
    try {
      final jobs = await _client.fetchJobs(sessionId);
      state = JobListLoaded(jobs);
    } catch (e) {
      state = JobListError(e.toString());
    }
  }

  /// Creates a one-shot job for +2 minutes (CA9 default).
  Future<void> create({required String name, required String message}) async {
    try {
      final schedule = jobScheduleToJson(
        JobSchedule.at(DateTime.now().add(const Duration(minutes: 2))),
      );
      await _client.createJob(
        sessionId: sessionId,
        name: name,
        scheduleJson: schedule,
        message: message,
      );
      await load();
    } catch (_) {
      // Keep the current list; the user sees the error on refresh.
    }
  }

  /// Pauses or resumes a job (CA10).
  Future<void> toggle(Job job, bool enabled) async {
    try {
      if (enabled) {
        await _client.resumeJob(sessionId, job.id);
      } else {
        await _client.pauseJob(sessionId, job.id);
      }
      await load();
    } catch (_) {
      // Silent: the switch reflects the gateway on the next load.
    }
  }
}

final jobListControllerProvider = StateNotifierProvider.family<
    JobListController, JobListState, String>((ref, sessionId) {
  throw UnimplementedError();
});