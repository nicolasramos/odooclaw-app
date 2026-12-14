// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'OdooClaw';

  @override
  String get connectWithOdoo => 'Connect with Odoo';

  @override
  String get odooUrlLabel => 'Odoo URL';

  @override
  String get userLabel => 'User';

  @override
  String get passwordLabel => 'Password';

  @override
  String get dbLabel => 'Database (optional)';

  @override
  String get connect => 'Connect';

  @override
  String get sessions => 'Sessions';

  @override
  String get noSessions => 'No sessions yet';

  @override
  String get chat => 'Chat';

  @override
  String get startWriting => 'Write to start';

  @override
  String get artifacts => 'Artifacts';

  @override
  String get noArtifacts => 'No artifacts';

  @override
  String get jobs => 'Jobs';

  @override
  String get noJobs => 'No scheduled jobs';

  @override
  String get newJob => 'New job';

  @override
  String get create => 'Create';

  @override
  String get cancel => 'Cancel';

  @override
  String get notSent => 'Not sent';

  @override
  String get viewRecord => 'View record in Odoo';

  @override
  String get odoo => 'Odoo';

  @override
  String get sessionExpired => 'Session expired';

  @override
  String get notFound => 'Not found';

  @override
  String get gatewayDown => 'The gateway is not responding';

  @override
  String get noConnection => 'No connection';

  @override
  String get badCredentials => 'Wrong credentials';

  @override
  String get dbMissing => 'Database name is missing';

  @override
  String get incompleteResponse => 'Incomplete response';

  @override
  String get onboardingIntro =>
      'Enter your Odoo URL and credentials. The app talks to your gateway with no extra configuration.';

  @override
  String get urlHint => 'https://my-odoo.example.com';

  @override
  String get dbHelper =>
      'Leave empty if your Odoo resolves the database by host';

  @override
  String get urlRequired => 'Enter the URL';

  @override
  String get urlHttpsRequired => 'The Odoo URL must use HTTPS';

  @override
  String get userRequired => 'Enter the user';

  @override
  String get passwordRequired => 'Enter the password';

  @override
  String get writeMessageHint => 'Write a message…';

  @override
  String get noSubject => '(no subject)';

  @override
  String get noSessionAvailable => 'Session not available';

  @override
  String get artifactNotFound => 'Artifact not found';

  @override
  String get loading => 'Loading…';

  @override
  String get artifactLabel => 'Artifact';

  @override
  String get once => 'once';

  @override
  String every(Object ms) {
    return 'every $ms ms';
  }

  @override
  String get paused => 'paused';

  @override
  String get jobNameLabel => 'Name';

  @override
  String get jobMessageLabel => 'Message';

  @override
  String get retry => 'Retry';

  @override
  String get voiceUnavailable => 'Voice input is not available on this device';

  @override
  String get attachmentUnavailable =>
      'Attachments are coming in a future release';

  @override
  String get recordNotSupported => 'This record is not supported in the viewer';
}
