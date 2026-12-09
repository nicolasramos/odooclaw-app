// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'OdooClaw';

  @override
  String get connectWithOdoo => 'Conectar con Odoo';

  @override
  String get odooUrlLabel => 'URL de Odoo';

  @override
  String get userLabel => 'Usuario';

  @override
  String get passwordLabel => 'Contraseña';

  @override
  String get dbLabel => 'Base de datos (opcional)';

  @override
  String get connect => 'Conectar';

  @override
  String get sessions => 'Sesiones';

  @override
  String get noSessions => 'Sin sesiones todavía';

  @override
  String get chat => 'Chat';

  @override
  String get startWriting => 'Escribe para empezar';

  @override
  String get artifacts => 'Artefactos';

  @override
  String get noArtifacts => 'Sin artefactos';

  @override
  String get jobs => 'Tareas';

  @override
  String get noJobs => 'Sin tareas programadas';

  @override
  String get newJob => 'Nueva tarea';

  @override
  String get create => 'Crear';

  @override
  String get cancel => 'Cancelar';

  @override
  String get notSent => 'No enviado';

  @override
  String get viewRecord => 'Ver registro en Odoo';

  @override
  String get odoo => 'Odoo';

  @override
  String get sessionExpired => 'Sesión caducada';

  @override
  String get notFound => 'No encontrado';

  @override
  String get gatewayDown => 'El gateway no responde';

  @override
  String get noConnection => 'Sin conexión';

  @override
  String get badCredentials => 'Credenciales incorrectas';

  @override
  String get dbMissing => 'Falta el nombre de la base de datos';

  @override
  String get incompleteResponse => 'Respuesta incompleta';
}
