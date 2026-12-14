/// Data models for the gateway contract (docs/CONTRACT.md).
///
/// Every mapper is tolerant: missing fields degrade to empty/`null`,
/// unknown fields are ignored, and wrong-typed fields do not throw.
/// The app must survive a gateway that changes its shape (forward
/// compatibility, D4).

String _str(dynamic v) => v is String ? v : '';
String? _strOpt(dynamic v) => v is String ? v : null;
int? _intOpt(dynamic v) => v is int ? v : null;
DateTime? _dateOpt(dynamic v) {
  if (v is String) return DateTime.tryParse(v);
  return null;
}

/// A chat session from `GET /app/sessions`.
class Session {
  const Session({
    required this.id,
    this.userId = '',
    this.workspace = '',
    this.channel = '',
    this.document = '',
    this.subject = '',
    this.state = '',
    this.lastMessage = '',
    this.updatedAt,
  });

  final String id;
  final String userId;
  final String workspace;
  final String channel;
  final String document;
  final String subject;
  final String state;
  final String lastMessage;
  final DateTime? updatedAt;

  factory Session.fromMap(Map<String, dynamic> map) => Session(
        id: _str(map['id']),
        userId: _str(map['user_id']),
        workspace: _str(map['workspace']),
        channel: _str(map['channel']),
        document: _str(map['document']),
        subject: _str(map['subject']),
        state: _str(map['state']),
        lastMessage: _str(map['last_message']),
        updatedAt: _dateOpt(map['updated_at']),
      );
}

/// An artifact from `GET /app/sessions/{id}/artifacts`.
class Artifact {
  const Artifact({
    required this.id,
    required this.name,
    this.artifactType = '',
    this.artifactRole = '',
    this.created,
    this.recordModel,
    this.recordResId,
    this.contentHtml = '',
    this.isTruncated = false,
  });

  final int id;
  final String name;
  final String artifactType;
  final String artifactRole;
  final DateTime? created;
  final String? recordModel;
  final int? recordResId;
  final String contentHtml;
  final bool isTruncated;

  bool get hasRecord => recordModel != null && recordResId != null;

  factory Artifact.fromMap(Map<String, dynamic> map) {
    final record = map['record'];
    return Artifact(
      id: map['id'] is int ? map['id'] as int : 0,
      name: _str(map['name']),
      artifactType: _str(map['artifact_type']),
      artifactRole: _str(map['artifact_role']),
      created: _dateOpt(map['created']),
      recordModel: record is Map ? _str(record['model']) : null,
      recordResId: record is Map ? _intOpt(record['res_id']) : null,
      contentHtml: _str(map['content_html']),
      isTruncated: map['content_truncated'] == true,
    );
  }
}

/// A scheduled job from `GET /app/sessions/{id}/jobs`.
class Job {
  const Job({
    required this.id,
    required this.name,
    required this.enabled,
    this.scheduleKind = '',
    this.scheduleExpr,
    this.scheduleTz,
    this.atMs,
    this.everyMs,
    this.sessionId,
    this.nextRunAtMs,
    this.state = '',
  });

  final String id;
  final String name;
  final bool enabled;
  final String scheduleKind;
  final String? scheduleExpr;
  final String? scheduleTz;
  final int? atMs;
  final int? everyMs;
  final String? sessionId;
  final int? nextRunAtMs;
  final String state;

  factory Job.fromMap(Map<String, dynamic> map) {
    final schedule = map['schedule'];
    final payload = map['payload'];
    return Job(
      id: _str(map['id']),
      name: _str(map['name']),
      enabled: map['enabled'] == true,
      scheduleKind: schedule is Map
          ? (schedule['atMs'] != null
              ? 'at'
              : schedule['everyMs'] != null
                  ? 'every'
                  : schedule['expr'] != null
                      ? 'expr'
                      : '')
          : '',
      scheduleExpr: schedule is Map ? _str(schedule['expr']) : null,
      scheduleTz: schedule is Map ? _str(schedule['tz']) : null,
      atMs: schedule is Map ? _intOpt(schedule['atMs']) : null,
      everyMs: schedule is Map ? _intOpt(schedule['everyMs']) : null,
      sessionId: payload is Map ? _strOpt(payload['sessionId']) : null,
      nextRunAtMs: _intOpt(map['next_run_at_ms']),
      state: _str(map['state']),
    );
  }
}

/// The bootstrap response from the Odoo module (D2 step 2).
class BootstrapResult {
  const BootstrapResult({
    required this.gatewayUrl,
    required this.token,
    required this.expiresAt,
    required this.userId,
    this.db,
  });

  final String gatewayUrl;
  final String token;
  final DateTime expiresAt;
  final String userId;
  final String? db;

  factory BootstrapResult.fromMap(Map<String, dynamic> map) => BootstrapResult(
        gatewayUrl: _str(map['gateway_url']),
        token: _str(map['token']),
        expiresAt: _dateOpt(map['expires_at']) ?? DateTime.now(),
        userId: _str(map['user_id']),
        db: map['db'] is String ? map['db'] as String : null,
      );
}