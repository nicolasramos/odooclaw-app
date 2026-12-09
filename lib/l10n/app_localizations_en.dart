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
}
