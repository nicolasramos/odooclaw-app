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

  @override
  String get onboardingIntro =>
      'Introduce la URL de tu Odoo y tus credenciales. La app habla con tu gateway sin configuración adicional.';

  @override
  String get urlHint => 'https://mi-odoo.example.com';

  @override
  String get dbHelper => 'Déjalo vacío si tu Odoo resuelve la base por host';

  @override
  String get urlRequired => 'Introduce la URL';

  @override
  String get urlHttpsRequired => 'La URL de Odoo debe usar HTTPS';

  @override
  String get userRequired => 'Introduce el usuario';

  @override
  String get passwordRequired => 'Introduce la contraseña';

  @override
  String get writeMessageHint => 'Escribe un mensaje…';

  @override
  String get noSubject => '(sin asunto)';

  @override
  String get noSessionAvailable => 'Sesión no disponible';

  @override
  String get artifactNotFound => 'Artefacto no encontrado';

  @override
  String get loading => 'Cargando…';

  @override
  String get artifactLabel => 'Artefacto';

  @override
  String get once => 'una vez';

  @override
  String every(Object ms) {
    return 'cada $ms ms';
  }

  @override
  String get paused => 'pausada';

  @override
  String get jobNameLabel => 'Nombre';

  @override
  String get jobMessageLabel => 'Mensaje';

  @override
  String get retry => 'Reintentar';

  @override
  String get voiceUnavailable => 'Dictado no disponible en este dispositivo';

  @override
  String get attachmentUnavailable =>
      'Los adjuntos llegan en una próxima versión';

  @override
  String get recordNotSupported =>
      'Este registro no está soportado en el visor';
}
