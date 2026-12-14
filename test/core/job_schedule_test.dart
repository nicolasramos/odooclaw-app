import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/core/job_schedule.dart';

void main() {
  group('JobSchedule mapping (D8)', () {
    test('atMs schedule maps to {"atMs": ...}', () {
      final when = DateTime.utc(2026, 12, 9, 10, 0);
      final json = jobScheduleToJson(JobSchedule.at(when));
      expect(json, {'atMs': when.millisecondsSinceEpoch});
    });

    test('everyMs schedule maps to {"everyMs": ...}', () {
      final json = jobScheduleToJson(const JobSchedule.every(Duration(hours: 2)));
      expect(json, {'everyMs': 2 * 60 * 60 * 1000});
    });

    test('expr schedule maps to {"expr": ..., "tz": <device tz>}', () {
      final json = jobScheduleToJson(
        const JobSchedule.expr('0 9 * * *'),
        deviceTimeZone: 'Europe/Madrid',
      );
      expect(json['expr'], '0 9 * * *');
      expect(json['tz'], 'Europe/Madrid');
    });

    test('missing device tz falls back to UTC', () {
      final json = jobScheduleToJson(const JobSchedule.expr('0 9 * * *'));
      expect(json['tz'], 'UTC');
    });

    test('unknown schedule kind throws a clear error', () {
      expect(
        () => jobScheduleToJson(const JobSchedule.unknown('weird')),
        throwsA(isA<FormatException>()),
      );
    });
  });
}