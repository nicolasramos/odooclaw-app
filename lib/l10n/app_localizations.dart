import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'OdooClaw'**
  String get appTitle;

  /// No description provided for @connectWithOdoo.
  ///
  /// In en, this message translates to:
  /// **'Connect with Odoo'**
  String get connectWithOdoo;

  /// No description provided for @odooUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Odoo URL'**
  String get odooUrlLabel;

  /// No description provided for @userLabel.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get userLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordLabel;

  /// No description provided for @dbLabel.
  ///
  /// In en, this message translates to:
  /// **'Database (optional)'**
  String get dbLabel;

  /// No description provided for @connect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get connect;

  /// No description provided for @sessions.
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get sessions;

  /// No description provided for @noSessions.
  ///
  /// In en, this message translates to:
  /// **'No sessions yet'**
  String get noSessions;

  /// No description provided for @chat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get chat;

  /// No description provided for @startWriting.
  ///
  /// In en, this message translates to:
  /// **'Write to start'**
  String get startWriting;

  /// No description provided for @artifacts.
  ///
  /// In en, this message translates to:
  /// **'Artifacts'**
  String get artifacts;

  /// No description provided for @noArtifacts.
  ///
  /// In en, this message translates to:
  /// **'No artifacts'**
  String get noArtifacts;

  /// No description provided for @jobs.
  ///
  /// In en, this message translates to:
  /// **'Jobs'**
  String get jobs;

  /// No description provided for @noJobs.
  ///
  /// In en, this message translates to:
  /// **'No scheduled jobs'**
  String get noJobs;

  /// No description provided for @newJob.
  ///
  /// In en, this message translates to:
  /// **'New job'**
  String get newJob;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @notSent.
  ///
  /// In en, this message translates to:
  /// **'Not sent'**
  String get notSent;

  /// No description provided for @viewRecord.
  ///
  /// In en, this message translates to:
  /// **'View record in Odoo'**
  String get viewRecord;

  /// No description provided for @odoo.
  ///
  /// In en, this message translates to:
  /// **'Odoo'**
  String get odoo;

  /// No description provided for @sessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Session expired'**
  String get sessionExpired;

  /// No description provided for @notFound.
  ///
  /// In en, this message translates to:
  /// **'Not found'**
  String get notFound;

  /// No description provided for @gatewayDown.
  ///
  /// In en, this message translates to:
  /// **'The gateway is not responding'**
  String get gatewayDown;

  /// No description provided for @noConnection.
  ///
  /// In en, this message translates to:
  /// **'No connection'**
  String get noConnection;

  /// No description provided for @badCredentials.
  ///
  /// In en, this message translates to:
  /// **'Wrong credentials'**
  String get badCredentials;

  /// No description provided for @dbMissing.
  ///
  /// In en, this message translates to:
  /// **'Database name is missing'**
  String get dbMissing;

  /// No description provided for @incompleteResponse.
  ///
  /// In en, this message translates to:
  /// **'Incomplete response'**
  String get incompleteResponse;

  /// No description provided for @onboardingIntro.
  ///
  /// In en, this message translates to:
  /// **'Enter your Odoo URL and credentials. The app talks to your gateway with no extra configuration.'**
  String get onboardingIntro;

  /// No description provided for @urlHint.
  ///
  /// In en, this message translates to:
  /// **'https://my-odoo.example.com'**
  String get urlHint;

  /// No description provided for @dbHelper.
  ///
  /// In en, this message translates to:
  /// **'Leave empty if your Odoo resolves the database by host'**
  String get dbHelper;

  /// No description provided for @urlRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the URL'**
  String get urlRequired;

  /// No description provided for @urlHttpsRequired.
  ///
  /// In en, this message translates to:
  /// **'The Odoo URL must use HTTPS'**
  String get urlHttpsRequired;

  /// No description provided for @userRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the user'**
  String get userRequired;

  /// No description provided for @passwordRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the password'**
  String get passwordRequired;

  /// No description provided for @writeMessageHint.
  ///
  /// In en, this message translates to:
  /// **'Write a message…'**
  String get writeMessageHint;

  /// No description provided for @noSubject.
  ///
  /// In en, this message translates to:
  /// **'(no subject)'**
  String get noSubject;

  /// No description provided for @noSessionAvailable.
  ///
  /// In en, this message translates to:
  /// **'Session not available'**
  String get noSessionAvailable;

  /// No description provided for @artifactNotFound.
  ///
  /// In en, this message translates to:
  /// **'Artifact not found'**
  String get artifactNotFound;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @artifactLabel.
  ///
  /// In en, this message translates to:
  /// **'Artifact'**
  String get artifactLabel;

  /// No description provided for @once.
  ///
  /// In en, this message translates to:
  /// **'once'**
  String get once;

  /// No description provided for @every.
  ///
  /// In en, this message translates to:
  /// **'every {ms} ms'**
  String every(Object ms);

  /// No description provided for @paused.
  ///
  /// In en, this message translates to:
  /// **'paused'**
  String get paused;

  /// No description provided for @jobNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get jobNameLabel;

  /// No description provided for @jobMessageLabel.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get jobMessageLabel;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @voiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Voice input is not available on this device'**
  String get voiceUnavailable;

  /// No description provided for @attachmentUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Attachments are coming in a future release'**
  String get attachmentUnavailable;

  /// No description provided for @recordNotSupported.
  ///
  /// In en, this message translates to:
  /// **'This record is not supported in the viewer'**
  String get recordNotSupported;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
