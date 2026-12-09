/// Job schedule mapping (D8, spec §8).
///
/// The job form produces one of three schedule shapes; this converts it
/// to the JSON the gateway's `CronService` expects, stamping the device
/// timezone on cron expressions.

sealed class JobSchedule {
  const JobSchedule();

  /// One-shot at an instant.
  const factory JobSchedule.at(DateTime at) = _At;

  /// Repeats every interval.
  const factory JobSchedule.every(Duration interval) = _Every;

  /// Cron expression in the device timezone.
  const factory JobSchedule.expr(String expression) = _Expr;

  /// Anything else (never produced by the form; kept for defence).
  const factory JobSchedule.unknown(String kind) = _Unknown;
}

class _At extends JobSchedule {
  const _At(this.at);
  final DateTime at;
}

class _Every extends JobSchedule {
  const _Every(this.interval);
  final Duration interval;
}

class _Expr extends JobSchedule {
  const _Expr(this.expression);
  final String expression;
}

class _Unknown extends JobSchedule {
  const _Unknown(this.kind);
  final String kind;
}

/// Converts a [JobSchedule] to the gateway JSON shape.
///
/// [deviceTimeZone] defaults to UTC when the caller has no timezone
/// (tests); the app always passes the real device tz.
Map<String, dynamic> jobScheduleToJson(
  JobSchedule schedule, {
  String deviceTimeZone = 'UTC',
}) {
  return switch (schedule) {
    _At(:final at) => {'atMs': at.millisecondsSinceEpoch},
    _Every(:final interval) => {'everyMs': interval.inMilliseconds},
    _Expr(:final expression) => {'expr': expression, 'tz': deviceTimeZone},
    _Unknown(:final kind) =>
      throw FormatException('Unknown job schedule kind: $kind'),
  };
}